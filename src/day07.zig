const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day07.txt");
const testData = @embedFile("data/day07.test.txt");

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

    pub fn midpoint(a: *const Coord, b: *const Coord) Coord {
        const xMin = @min(a.x, b.x);
        const yMin = @min(a.y, b.y);
        const xMax = @max(a.x, b.x);
        const yMax = @max(a.y, b.y);

        return .{ .x = xMin + (@divTrunc(xMax - xMin, 2)), .y = yMin + (@divTrunc(yMax - yMin, 2)) };
    }
};

const Location = struct {
    label: []const u8,
    instruction: []const u8,
    coord: ?Coord = null,

    pub fn init(line: []const u8) Location {
        const i = indexOf(u8, line, ' ').?;

        return .{ .label = line[0..i], .instruction = line };
    }
};

fn createLocationMap(s: []const u8) !std.StringHashMap(Location) {
    var map = std.StringHashMap(Location).init(gpa);
    errdefer map.deinit();

    var lines = tokenizeAny(u8, s, "\r\n");
    while (lines.next()) |line| {
        const loc = Location.init(line);
        try map.put(loc.label, loc);
    }

    return map;
}

fn parseInstruction(map: *std.StringHashMap(Location), l: []const u8) Coord {
    if (!map.contains(l)) print("Not found label: {s}\n", .{l});
    const instruction = map.get(l).?.instruction;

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

        const a = parseInstruction(map, sa);
        const b = parseInstruction(map, sb);
        c = Coord.midpoint(&a, &b);
    } else {
        _ = it.next();
        const from = it.next().?;
        const delta = Coord.fromString(op);
        c = parseInstruction(map, from);
        c.add(&delta);
    }

    map.getPtr(label).?.coord = c;
    return c;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var map = try createLocationMap(data);
    defer map.deinit();

    const s = parseInstruction(&map, "SHOVEL");
    print("Part 1: {f}\n", .{s});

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
    var map = try createLocationMap(testData);
    defer map.deinit();

    const c = parseInstruction(&map, "SHOVEL");
    assert(c.x == 10185 and c.y == 13797);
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
