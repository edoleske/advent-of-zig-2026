const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const z3 = @import("z");

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day07.txt");
const testData = @embedFile("data/day07.test.txt");

const Day07Error = error{ NoLabelInstruction, DependsOnMissing };

const Coord = struct {
    x: i32,
    y: i32,

    pub fn fromString(str: []const u8) Coord {
        var it = tokenizeSca(u8, str, ',');
        const sx = it.next().?;
        const sy = it.next().?;

        return .{
            .x = parseInt(i32, sx, 10) catch 0,
            .y = parseInt(i32, sy, 10) catch 0,
        };
    }

    pub fn format(self: Coord, writer: *std.Io.Writer) !void {
        try writer.print("({},{})", .{ self.x, self.y });
    }

    pub fn add(self: *Coord, other: *const Coord) void {
        self.x += other.x;
        self.y += other.y;
    }

    pub fn sub(self: *Coord, other: *const Coord) void {
        self.x -= other.x;
        self.y -= other.y;
    }

    pub fn midpoint(a: *const Coord, b: *const Coord) Coord {
        const xMin = @min(a.x, b.x);
        const yMin = @min(a.y, b.y);
        const xMax = @max(a.x, b.x);
        const yMax = @max(a.y, b.y);

        return .{ .x = xMin + (@divTrunc(xMax - xMin, 2)), .y = yMin + (@divTrunc(yMax - yMin, 2)) };
    }
};

const Location = struct {
    id: usize,
    instructions: std.ArrayListUnmanaged([]const u8) = .empty,
    coord: ?Coord = null,

    pub fn init(id: usize) Location {
        return .{ .id = id };
    }

    pub fn deinit(self: *Location) void {
        self.instructions.deinit(gpa);
    }

    pub fn appendInstruction(self: *Location, line: []const u8) !void {
        try self.instructions.append(gpa, line);
    }
};

const LocMap = struct {
    map: std.AutoHashMapUnmanaged(usize, Location) = .empty,
    ids: std.StringHashMap(usize) = std.StringHashMap(usize).init(gpa),

    pub fn deinit(self: *LocMap) void {
        var it = self.map.valueIterator();
        while (it.next()) |loc| {
            loc.deinit();
        }
        self.map.deinit(gpa);
        self.ids.deinit();
    }

    pub fn get(self: *const LocMap, label: []const u8) ?Location {
        if (self.ids.get(label)) |id| {
            return self.map.get(id);
        }
        return null;
    }

    pub fn getPtr(self: *LocMap, label: []const u8) ?*Location {
        if (self.ids.get(label)) |id| {
            return self.map.getPtr(id);
        }
        return null;
    }

    pub fn registerId(self: *LocMap, label: []const u8) !usize {
        if (self.ids.get(label)) |id| return id;

        const newId = self.map.count();
        try self.ids.put(label, newId);
        return newId;
    }
};

fn extractLabel(line: []const u8) []const u8 {
    const i = indexOf(u8, line, ' ').?;
    return line[0..i];
}

fn stringLessThan(_: void, lhs: []const u8, rhs: []const u8) bool {
    return std.mem.order(u8, lhs, rhs) == .lt;
}

fn createLocationMap(s: []const u8) !LocMap {
    var locmap: LocMap = .{};
    errdefer locmap.deinit();

    var instructions: std.ArrayList([]const u8) = .empty;
    defer instructions.deinit(gpa);

    var lineIt = tokenizeAny(u8, s, "\r\n");
    while (lineIt.next()) |line| {
        try instructions.append(gpa, line);
    }
    std.mem.sort([]const u8, instructions.items, {}, stringLessThan);

    // Collect labels with matching instructions into the same IDs
    var aliasBuffer: std.ArrayList([]const u8) = .empty;
    defer aliasBuffer.deinit(gpa);

    var i: usize = 0;
    while (i < instructions.items.len) : (i += 1) {
        const label = extractLabel(instructions.items[i]);

        var subi = i;
        while (subi < instructions.items.len and std.mem.eql(u8, label, extractLabel(instructions.items[subi]))) : (subi += 1) {
            const match = instructions.items[subi][label.len..];
            for (subi + 1..instructions.items.len) |j| {
                if (std.mem.eql(u8, label, extractLabel(instructions.items[j]))) continue;

                if (std.mem.endsWith(u8, instructions.items[j], match)) {
                    const alias = instructions.items[j][0..indexOf(u8, instructions.items[j], ' ').?];
                    try aliasBuffer.append(gpa, alias);
                }
            }
        }
        if (subi - i > 1) i += (subi - i - 1);

        var id: ?usize = locmap.ids.get(label);
        if (id == null) {
            for (aliasBuffer.items) |alias| {
                if (locmap.ids.get(alias)) |n| {
                    id = n;
                    break;
                }
            }
            if (id == null) {
                id = try locmap.registerId(label);
            }
        }

        for (aliasBuffer.items) |alias| {
            try locmap.ids.put(alias, id.?);
        }
        aliasBuffer.clearRetainingCapacity();

        try locmap.map.put(gpa, id.?, Location.init(id.?));
    }

    // Add instructions to locations
    for (instructions.items) |instruction| {
        const label = instruction[0..indexOf(u8, instruction, ' ').?];
        if (locmap.getPtr(label)) |location| {
            try location.appendInstruction(instruction);
        }
    }

    return locmap;
}

fn recurseLabel(map: *LocMap, l: []const u8) Day07Error!Coord {
    if (map.get(l) == null) {
        return Day07Error.NoLabelInstruction;
    }

    const loc = map.get(l).?;
    if (loc.coord) |coord| return coord;

    const instructions = map.get(l).?.instructions;

    for (instructions.items) |instruction| {
        const c = parseInstruction(map, instruction) catch {
            continue;
        };
        return c;
    }

    return Day07Error.DependsOnMissing;
}

fn parseInstruction(map: *LocMap, instruction: []const u8) Day07Error!Coord {
    var it = tokenizeSca(u8, instruction, ' ');
    const label = it.next().?;

    if (map.get(label).?.coord) |c| {
        return c;
    }

    _ = it.next();
    const op = it.next().?;

    var c: Coord = undefined;
    if (std.mem.eql(u8, op, "at")) {
        const sCoord = it.next().?;
        c = Coord.fromString(sCoord);
    } else if (std.mem.eql(u8, op, "between")) {
        const sa = it.next().?;
        _ = it.next();
        const sb = it.next().?;

        const a = try recurseLabel(map, sa);
        const b = try recurseLabel(map, sb);
        c = Coord.midpoint(&a, &b);
    } else {
        _ = it.next();
        const from = it.next().?;
        const delta = Coord.fromString(op);
        c = try recurseLabel(map, from);
        c.add(&delta);
    }

    map.getPtr(label).?.coord = c;
    return c;
}

// TODO: Remove this after testing
fn printMap(map: *LocMap, io: std.Io) !void {
    var file = try std.Io.Dir.cwd().createFile(io, "test.txt", .{});
    defer file.close(io);
    var buf: [4096]u8 = undefined;
    var fileWriter = file.writerStreaming(io, &buf);
    const writer = &fileWriter.interface;

    var locations = map.map.valueIterator();
    while (locations.next()) |location| {
        const l = location.*;

        for (l.instructions.items) |instruction| {
            try writer.print("{s}\n", .{instruction});
        }

        try writer.print("{d} - ", .{l.id});
        if (l.coord) |c| {
            try writer.print("{f}\n", .{c});
        } else {
            try writer.print("?\n", .{});
        }
    }

    try writer.flush();
}

const Instruction = struct {
    line: []const u8,
    label: []const u8,
    delta: ?Coord,
    other1: ?[]const u8,
    other2: ?[]const u8,
    at: ?Coord,

    pub fn init(line: []const u8) Instruction {
        var it = tokenizeSca(u8, line, ' ');
        const label = it.next().?;

        var delta: ?Coord = null;
        var other1: ?[]const u8 = null;
        var other2: ?[]const u8 = null;
        var at: ?Coord = null;

        _ = it.next();
        const op = it.next().?;
        if (op[0] == '+' or op[0] == '-') {
            _ = it.next();
            other1 = it.next().?;
            delta = Coord.fromString(op);
        } else if (std.mem.eql(u8, op, "at")) {
            const sCoord = it.next().?;
            at = Coord.fromString(sCoord);
        } else if (std.mem.eql(u8, op, "between")) {
            other1 = it.next().?;
            _ = it.next();
            other2 = it.next().?;
        }

        return .{ .line = line, .label = label, .delta = delta, .other1 = other1, .other2 = other2, .at = at };
    }

    pub fn isValid(self: *const Instruction) bool {
        return self.at != null or (self.delta != null and self.other1 != null) or (self.other1 != null and self.other2 != null);
    }

    pub fn ruleEqual(self: *const Instruction, other: *const Instruction) bool {
        const deltaEqual = (self.delta == null and other.delta == null) or (self.delta != null and other.delta != null and std.meta.eql(self.delta.?, other.delta.?));
        const other1Equal = (self.other1 == null and other.other1 == null) or (self.other1 != null and other.other1 != null and std.mem.eql(u8, self.other1.?, other.other1.?));
        const other2Equal = (self.other2 == null and other.other2 == null) or (self.other2 != null and other.other2 != null and std.mem.eql(u8, self.other2.?, other.other2.?));
        return deltaEqual and other1Equal and other2Equal;
    }
};

const LocationMap = struct {
    instructions: std.ArrayList(Instruction),
    coordinateMap: std.AutoHashMapUnmanaged(usize, Coord),
    idMap: std.StringHashMapUnmanaged(usize),

    pub fn init(input: []const u8) !LocationMap {
        var instructions: std.ArrayList(Instruction) = .empty;
        errdefer instructions.deinit(gpa);

        var lines = tokenizeAny(u8, input, "\r\n");
        while (lines.next()) |line| {
            const instruction = Instruction.init(line);
            if (!instruction.isValid()) unreachable;
            try instructions.append(gpa, instruction);
        }

        var coordinateMap: std.AutoHashMapUnmanaged(usize, Coord) = .empty;
        errdefer coordinateMap.deinit(gpa);

        var idMap: std.StringHashMapUnmanaged(usize) = .empty;
        errdefer idMap.deinit(gpa);

        for (0..instructions.items.len) |i| {
            const instruction = instructions.items[i];
            if (idMap.contains(instruction.label)) continue;

            try idMap.put(gpa, instruction.label, i);
            if (instruction.at != null) continue;

            for (i + 1..instructions.items.len) |j| {
                const sister = instructions.items[j];
                if (sister.ruleEqual(&instruction)) {
                    try idMap.put(gpa, sister.label, i);
                }
            }
        }

        return .{ .instructions = instructions, .coordinateMap = coordinateMap, .idMap = idMap };
    }

    pub fn deinit(self: *LocationMap) void {
        self.instructions.deinit(gpa);
        self.coordinateMap.deinit(gpa);
        self.idMap.deinit(gpa);
    }

    pub fn get(self: *const LocationMap, label: []const u8) ?Coord {
        if (self.idMap.get(label)) |id| {
            return self.coordinateMap.get(id);
        }
        return null;
    }

    pub fn populate(self: *LocationMap) !void {
        for (self.instructions.items) |instruction| {
            try self.parsei(instruction);
        }

        var s: u32 = 0;
        while (self.coordinateMap.size > s) {
            s = self.coordinateMap.size;

            for (self.instructions.items) |instruction| {
                try self.parsei(instruction);
            }
        }
    }

    fn parsei(self: *LocationMap, instruction: Instruction) !void {
        const labelId = self.idMap.get(instruction.label).?;
        const labelKnown = self.coordinateMap.contains(labelId);

        if (instruction.delta != null) {
            var fromId = self.idMap.get(instruction.other1.?);
            if (labelKnown and (fromId == null or !self.coordinateMap.contains(fromId.?))) {
                if (fromId == null) {
                    fromId = self.idMap.size;
                    try self.idMap.put(gpa, instruction.other1.?, fromId.?);
                }

                var coord = self.coordinateMap.get(labelId).?;
                coord.add(&instruction.delta.?);
                try self.coordinateMap.put(gpa, fromId.?, coord);
            }

            if (fromId != null and self.coordinateMap.contains(fromId.?) and !labelKnown) {
                var coord = self.coordinateMap.get(fromId.?).?;
                coord.add(&instruction.delta.?);
                try self.coordinateMap.put(gpa, labelId, coord);
            }
        } else if (!labelKnown and instruction.at != null) {
            try self.coordinateMap.put(gpa, labelId, instruction.at.?);
        } else if (instruction.other2 != null) {
            var a = self.get(instruction.other1.?);
            var b = self.get(instruction.other2.?);

            if (!labelKnown and a != null and b != null) {
                try self.coordinateMap.put(gpa, labelId, Coord.midpoint(&a.?, &b.?));
            } else if (labelKnown and a != null and b == null) {
                var bId = self.idMap.get(instruction.other2.?);
                if (bId == null) {
                    bId = self.idMap.size;
                    try self.idMap.put(gpa, instruction.other2.?, bId.?);
                }
                var c = self.coordinateMap.get(labelId).?;
                c.sub(&a.?);
                c.add(&self.coordinateMap.get(labelId).?);
                try self.coordinateMap.put(gpa, bId.?, c);
            } else if (labelKnown and a == null and b != null) {
                var aId = self.idMap.get(instruction.other1.?);
                if (aId == null) {
                    aId = self.idMap.size;
                    try self.idMap.put(gpa, instruction.other1.?, aId.?);
                }
                var c = self.coordinateMap.get(labelId).?;
                c.sub(&b.?);
                c.add(&self.coordinateMap.get(labelId).?);
                try self.coordinateMap.put(gpa, aId.?, c);
            }
        }
    }
};

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var map = try LocationMap.init(data);
    defer map.deinit();

    try map.populate();

    const coord = map.get("SHOVEL");
    print("Part 1: {f}\n", .{coord.?});

    const cfg = z3.Z3_mk_config();
    defer z3.Z3_del_config(cfg);

    const zctx = z3.Z3_mk_context(cfg);
    defer z3.Z3_del_context(zctx);

    const xSolver = z3.Z3_mk_solver(zctx);
    z3.Z3_solver_inc_ref(zctx, xSolver);
    defer z3.Z3_solver_dec_ref(zctx, xSolver);

    const ySolver = z3.Z3_mk_solver(zctx);
    z3.Z3_solver_inc_ref(zctx, ySolver);
    defer z3.Z3_solver_dec_ref(zctx, ySolver);

    for (map.instructions.items) |instruction| {
        if (instruction.other1 != null and !map.idMap.contains(instruction.other1.?)) {
            try map.idMap.put(gpa, instruction.other1.?, map.idMap.size);
        }
        if (instruction.other2 != null and !map.idMap.contains(instruction.other2.?)) {
            try map.idMap.put(gpa, instruction.other2.?, map.idMap.size);
        }
    }

    const int_sort = z3.Z3_mk_real_sort(zctx);
    var variables: std.StringHashMapUnmanaged(?*z3.struct__Z3_ast) = .empty;
    defer variables.deinit(gpa);

    var symbolIt = map.idMap.keyIterator();
    while (symbolIt.next()) |symbol| {
        const cString = try gpa.dupeSentinel(u8, symbol.*, 0);
        defer gpa.free(cString);

        const str = z3.Z3_mk_string_symbol(zctx, cString);
        const v = z3.Z3_mk_const(zctx, str, int_sort);
        try variables.put(gpa, symbol.*, v);

        // if (map.get(symbol.*)) |xy| {
        //     const x = z3.Z3_mk_int(zctx, xy.x, int_sort);
        //     const y = z3.Z3_mk_int(zctx, xy.y, int_sort);
        //     const xeq = z3.Z3_mk_eq(zctx, v, x);
        //     const yeq = z3.Z3_mk_eq(zctx, v, y);
        //     z3.Z3_solver_assert(zctx, xSolver, xeq);
        //     z3.Z3_solver_assert(zctx, ySolver, yeq);
        // }
    }

    const two = z3.Z3_mk_real(zctx, 2, 1);
    for (map.instructions.items) |instruction| {
        const label = variables.get(instruction.label).?;

        if (instruction.at != null) {
            const x = z3.Z3_mk_real(zctx, instruction.at.?.x, 1);
            const y = z3.Z3_mk_real(zctx, instruction.at.?.y, 1);
            const xeq = z3.Z3_mk_eq(zctx, label, x);
            const yeq = z3.Z3_mk_eq(zctx, label, y);
            z3.Z3_solver_assert(zctx, xSolver, xeq);
            z3.Z3_solver_assert(zctx, ySolver, yeq);
        } else if (instruction.delta != null) {
            const o1 = variables.get(instruction.other1.?).?;
            const x = z3.Z3_mk_real(zctx, instruction.delta.?.x, 1);
            const y = z3.Z3_mk_real(zctx, instruction.delta.?.y, 1);
            const xeq = z3.Z3_mk_eq(zctx, label, z3.Z3_mk_add(zctx, 2, &[_]z3.Z3_ast{ o1, x }));
            const yeq = z3.Z3_mk_eq(zctx, label, z3.Z3_mk_add(zctx, 2, &[_]z3.Z3_ast{ o1, y }));
            z3.Z3_solver_assert(zctx, xSolver, xeq);
            z3.Z3_solver_assert(zctx, ySolver, yeq);
        } else if (instruction.other2 != null) {
            const o1 = variables.get(instruction.other1.?).?;
            const o2 = variables.get(instruction.other2.?).?;

            const lhs = z3.Z3_mk_mul(zctx, 2, &[_]z3.Z3_ast{ two, label });
            const rhs = z3.Z3_mk_add(zctx, 2, &[_]z3.Z3_ast{ o1, o2 });
            const eq = z3.Z3_mk_eq(zctx, lhs, rhs);
            z3.Z3_solver_assert(zctx, xSolver, eq);
            z3.Z3_solver_assert(zctx, ySolver, eq);
        }
    }

    const xStat = z3.Z3_solver_check(zctx, xSolver);
    const yStat = z3.Z3_solver_check(zctx, ySolver);
    if (xStat == z3.Z3_L_TRUE and yStat == z3.Z3_L_TRUE) {
        const xModel = z3.Z3_solver_get_model(zctx, xSolver);
        z3.Z3_model_inc_ref(zctx, xModel);
        defer z3.Z3_model_dec_ref(zctx, xModel);

        const yModel = z3.Z3_solver_get_model(zctx, ySolver);
        z3.Z3_model_inc_ref(zctx, yModel);
        defer z3.Z3_model_dec_ref(zctx, yModel);

        const symbol = variables.get("X").?;
        var xAst: z3.Z3_ast = null;
        _ = z3.Z3_model_eval(zctx, xModel, symbol, true, &xAst);
        var yAst: z3.Z3_ast = null;
        _ = z3.Z3_model_eval(zctx, yModel, symbol, true, &yAst);
        assert(xAst != null and yAst != null);

        var x: i64 = 0;
        _ = z3.Z3_get_numeral_int64(zctx, xAst, &x);
        var y: i64 = 0;
        _ = z3.Z3_get_numeral_int64(zctx, yAst, &y);

        print("Part 2: {},{}\n", .{ x, y });
    } else {
        print("Z3 Failed: {} {}\n", .{ xStat, yStat });
    }

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "coord" {
    var a: Coord = .{ .x = 2, .y = -1 };
    const b: Coord = .{ .x = 6, .y = 3 };

    const mid = Coord.midpoint(&a, &b);
    assert(mid.x == 4 and mid.y == 1);

    a.add(&b);
    assert(a.x == 8 and a.y == 2);

    const s = Coord.fromString("-12,+32");
    assert(s.x == -12 and s.y == 32);
}

test "part1" {
    // var map = try createLocationMap(testData);
    // defer map.deinit();

    // const c = try recurseLabel(&map, "SHOVEL");
    // assert(c.x == 10185 and c.y == 13797);

    var map = try LocationMap.init(testData);
    defer map.deinit();

    try map.populate();

    const c = map.get("SHOVEL");
    assert(c != null and c.?.x == 10185 and c.?.y == 13797);
}

test "part2" {
    var map = try LocationMap.init(data);
    defer map.deinit();

    try map.populate();

    // for (map.instructions.items) |instruction| {
    //     const condition = map.get(instruction.label) != null and (instruction.other1 == null or map.get(instruction.other1.?) != null) and (instruction.other2 == null or map.get(instruction.other2.?) != null);
    //     if (condition) {
    //         print("*{s}\n", .{instruction.line});
    //     } else {
    //         print("{s}\n", .{instruction.line});
    //     }
    // }
}

test "z3" {
    const cfg = z3.Z3_mk_config();
    defer z3.Z3_del_config(cfg);

    const zctx = z3.Z3_mk_context(cfg);
    defer z3.Z3_del_context(zctx);

    const xSolver = z3.Z3_mk_solver(zctx);
    z3.Z3_solver_inc_ref(zctx, xSolver);
    defer z3.Z3_solver_dec_ref(zctx, xSolver);

    const ySolver = z3.Z3_mk_solver(zctx);
    z3.Z3_solver_inc_ref(zctx, ySolver);
    defer z3.Z3_solver_dec_ref(zctx, ySolver);

    var map = try LocationMap.init(testData);
    defer map.deinit();

    try map.populate();

    for (map.instructions.items) |instruction| {
        if (instruction.other1 != null and !map.idMap.contains(instruction.other1.?)) {
            try map.idMap.put(gpa, instruction.other1.?, map.idMap.size);
        }
        if (instruction.other2 != null and !map.idMap.contains(instruction.other2.?)) {
            try map.idMap.put(gpa, instruction.other2.?, map.idMap.size);
        }
    }

    const int_sort = z3.Z3_mk_int_sort(zctx);
    var variables: std.StringHashMapUnmanaged(?*z3.struct__Z3_ast) = .empty;
    defer variables.deinit(gpa);

    var symbolIt = map.idMap.keyIterator();
    while (symbolIt.next()) |symbol| {
        const cString = try gpa.dupeSentinel(u8, symbol.*, 0);
        defer gpa.free(cString);

        const s = z3.Z3_mk_string_symbol(zctx, cString);
        const v = z3.Z3_mk_const(zctx, s, int_sort);
        try variables.put(gpa, symbol.*, v);
    }

    const two = z3.Z3_mk_int(zctx, 2, int_sort);
    for (map.instructions.items) |instruction| {
        const label = variables.get(instruction.label).?;

        if (instruction.at != null) {
            const x = z3.Z3_mk_int(zctx, instruction.at.?.x, int_sort);
            const y = z3.Z3_mk_int(zctx, instruction.at.?.y, int_sort);
            const xeq = z3.Z3_mk_eq(zctx, label, x);
            const yeq = z3.Z3_mk_eq(zctx, label, y);
            z3.Z3_solver_assert(zctx, xSolver, xeq);
            z3.Z3_solver_assert(zctx, ySolver, yeq);
        } else if (instruction.delta != null) {
            const o1 = variables.get(instruction.other1.?).?;
            const x = z3.Z3_mk_int(zctx, instruction.delta.?.x, int_sort);
            const y = z3.Z3_mk_int(zctx, instruction.delta.?.y, int_sort);
            const xeq = z3.Z3_mk_eq(zctx, z3.Z3_mk_sub(zctx, 2, &[_]z3.Z3_ast{ label, o1 }), x);
            const yeq = z3.Z3_mk_eq(zctx, z3.Z3_mk_sub(zctx, 2, &[_]z3.Z3_ast{ label, o1 }), y);
            z3.Z3_solver_assert(zctx, xSolver, xeq);
            z3.Z3_solver_assert(zctx, ySolver, yeq);
        } else if (instruction.other2 != null) {
            const o1 = variables.get(instruction.other1.?).?;
            const o2 = variables.get(instruction.other2.?).?;

            const lhs = z3.Z3_mk_mul(zctx, 2, &[_]z3.Z3_ast{ two, label });
            const rhs = z3.Z3_mk_add(zctx, 2, &[_]z3.Z3_ast{ o1, o2 });
            const eq = z3.Z3_mk_eq(zctx, lhs, rhs);
            z3.Z3_solver_assert(zctx, xSolver, eq);
            z3.Z3_solver_assert(zctx, ySolver, eq);
        }
    }

    const xStat = z3.Z3_solver_check(zctx, xSolver);
    const yStat = z3.Z3_solver_check(zctx, ySolver);
    assert(xStat == z3.Z3_L_TRUE and yStat == z3.Z3_L_TRUE);

    const xModel = z3.Z3_solver_get_model(zctx, xSolver);
    z3.Z3_model_inc_ref(zctx, xModel);
    defer z3.Z3_model_dec_ref(zctx, xModel);

    const yModel = z3.Z3_solver_get_model(zctx, ySolver);
    z3.Z3_model_inc_ref(zctx, yModel);
    defer z3.Z3_model_dec_ref(zctx, yModel);

    const symbol = variables.get("SHOVEL").?;
    var xAst: z3.Z3_ast = null;
    _ = z3.Z3_model_eval(zctx, xModel, symbol, true, &xAst);
    var yAst: z3.Z3_ast = null;
    _ = z3.Z3_model_eval(zctx, yModel, symbol, true, &yAst);
    assert(xAst != null and yAst != null);

    var x: i64 = 0;
    _ = z3.Z3_get_numeral_int64(zctx, xAst, &x);
    var y: i64 = 0;
    _ = z3.Z3_get_numeral_int64(zctx, yAst, &y);

    assert(x == 10185 and y == 13797);
}

// Useful stdlib functions
const tokenizeAny = std.mem.tokenizeAny;
const tokenizeSeq = std.mem.tokenizeSequence;
const tokenizeSca = std.mem.tokenizeScalar;
const splitAny = std.mem.splitAny;
const splitSeq = std.mem.splitSequence;
const splitSca = std.mem.splitScalar;
const indexOf = std.mem.indexOfScalar;
const indexOfAny = std.mem.indexOfAny;
const indexOfStr = std.mem.indexOfPosLinear;
const lastIndexOf = std.mem.lastIndexOfScalar;
const lastIndexOfAny = std.mem.lastIndexOfAny;
const lastIndexOfStr = std.mem.lastIndexOfLinear;
const trim = std.mem.trim;
const sliceMin = std.mem.min;
const sliceMax = std.mem.max;

const parseInt = std.fmt.parseInt;
const parseFloat = std.fmt.parseFloat;

const print = std.debug.print;
const assert = std.debug.assert;

const sort = std.sort.block;
const asc = std.sort.asc;
const desc = std.sort.desc;

// Generated from template/template.zig.
// Run `zig build generate` to update.
// Only unmodified days will be updated.
