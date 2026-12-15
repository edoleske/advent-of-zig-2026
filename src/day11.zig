const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day11.txt");
const testData = @embedFile("data/day11.test.txt");

const Range = struct {
    min: i64,
    max: i64,

    pub fn expand(self: *Range, n: i64) void {
        self.min = @min(self.min, n);
        self.max = @max(self.max, n);
    }

    pub fn width(self: *const Range) usize {
        return @intCast(self.max - self.min);
    }
};

const Instruction = struct {
    add: bool,
    operand: i64,
    gt: ?bool = null,
    condition: ?i64 = null,

    pub fn fromString(str: []const u8) Instruction {
        var tokens = tokenizeSca(u8, str, ' ');

        // Skip "acc = "
        _ = tokens.next();
        _ = tokens.next();

        var add: bool = undefined;
        var operand: i64 = undefined;
        if (tokens.next()) |token| {
            if (std.mem.eql(u8, token, "acc")) {
                add = true;
                _ = tokens.next();
                const n = tokens.next().?;
                operand = parseInt(i64, n, 10) catch 0;
            } else {
                add = false;
                operand = parseInt(i64, token, 10) catch 0;

                // Advance to where other branch would be in iterator
                _ = tokens.next();
                _ = tokens.next();
            }
        }

        var instruction: Instruction = .{ .add = add, .operand = operand };

        // Optional condition
        if (tokens.next()) |_| {
            _ = tokens.next();
            if (tokens.next()) |op| {
                instruction.gt = op[0] == '>';
            }
            if (tokens.next()) |condition| {
                instruction.condition = parseInt(i64, condition, 10) catch 0;
            }

            if (instruction.gt == null or instruction.condition == null) {
                unreachable;
            }
        }

        return instruction;
    }

    pub fn display(self: *const Instruction) void {
        print("acc = ", .{});

        if (self.add) {
            print("acc + {} ", .{self.operand});
        } else {
            print("{} - acc ", .{self.operand});
        }

        if (self.condition) |condition| {
            const c: u8 = if (self.gt.?) '>' else '<';
            print("if acc {c} {}", .{ c, condition });
        }
        print("\n", .{});
    }

    pub fn apply(self: *const Instruction, acc: i64) i64 {
        if (!self.meetsCondition(acc)) return acc;

        if (self.add) {
            return acc + self.operand;
        }
        return self.operand - acc;
    }

    fn reverse(self: *const Instruction, target: i64) i64 {
        if (self.add) {
            return target - self.operand;
        }
        return self.operand - target;
    }

    pub fn reverseRange(self: *const Instruction, out: Range) Range {
        const minTarget = self.reverse(out.min);
        const maxTarget = self.reverse(out.max);

        if (self.condition == null or (self.meetsCondition(out.min) and self.meetsCondition(out.max))) {
            return .{ .min = @min(minTarget, maxTarget), .max = @max(minTarget, maxTarget) };
        }

        if (!self.meetsCondition(minTarget) and !self.meetsCondition(maxTarget)) {
            return out;
        }

        var in: Range = .{ .min = std.math.maxInt(i64), .max = std.math.minInt(i64) };

        for ([_]i64{ minTarget, maxTarget }) |n| {
            if (!self.meetsCondition(n)) continue;
            in.expand(n);
        }

        for ([_]i64{ out.min, out.max }) |n| {
            if (self.meetsCondition(n)) continue;
            in.expand(n);
        }

        return in;
    }

    fn meetsCondition(self: *const Instruction, acc: i64) bool {
        if (self.gt == null or self.condition == null) return true;

        return (self.gt.? and acc > self.condition.?) or (!self.gt.? and acc < self.condition.?);
    }
};

fn parseInstructions(str: []const u8) !std.ArrayList(Instruction) {
    var list: std.ArrayList(Instruction) = .empty;
    errdefer list.deinit(gpa);

    var it = tokenizeAny(u8, str, "\r\n");
    while (it.next()) |line| {
        const instruction = Instruction.fromString(line);
        try list.append(gpa, instruction);
    }

    return list;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var instructions = try parseInstructions(data);
    defer instructions.deinit(gpa);

    var location: i64 = 2026;
    for (instructions.items) |instruction| {
        location = instruction.apply(location);
    }

    print("Part 1: {}\n", .{location});

    var r: Range = .{ .min = 2026, .max = 2026 };

    for (0..instructions.items.len) |offset| {
        const index = instructions.items.len - 1 - offset;
        const instruction = instructions.items[index];
        r = instruction.reverseRange(r);
    }

    var total: usize = 0;
    for (0..r.width() + 1) |i| {
        var acc = r.min + @as(i64, @intCast(i));
        for (instructions.items) |instruction| {
            acc = instruction.apply(acc);
        }
        if (acc == 2026) total += 1;
    }
    print("Part 2: {}\n", .{total});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    var instructions = try parseInstructions(testData);
    defer instructions.deinit(gpa);

    var location: i64 = 2026;
    for (instructions.items) |instruction| {
        location = instruction.apply(location);
    }

    assert(location == 3545);
}

test "part2" {
    var instructions = try parseInstructions(testData);
    defer instructions.deinit(gpa);

    var queue: std.Deque(i64) = .empty;
    defer queue.deinit(gpa);
    try queue.pushBack(gpa, 2026);

    var r: Range = .{ .min = 2026, .max = 2026 };

    for (0..instructions.items.len) |offset| {
        const index = instructions.items.len - 1 - offset;
        const instruction = instructions.items[index];

        var it = queue.iterator();
        while (it.next()) |n| {
            print("{} ", .{n});
        }
        print("\nMin: {}, Max: {}\n", .{ r.min, r.max });

        instruction.display();

        r = instruction.reverseRange(r);

        const len = queue.len;
        for (0..len) |_| {
            const node = queue.popFront().?;
            const target = instruction.reverse(node);

            if (instruction.condition == null) {
                try queue.pushBack(gpa, target);
                continue;
            }

            if (!instruction.meetsCondition(node)) {
                try queue.pushBack(gpa, node);
            }

            if (instruction.meetsCondition(target)) {
                try queue.pushBack(gpa, target);
            }
        }
    }

    var total: usize = 0;
    for (0..r.width() + 1) |i| {
        var acc = r.min + @as(i64, @intCast(i));
        for (instructions.items) |instruction| {
            acc = instruction.apply(acc);
        }
        if (acc == 2026) total += 1;
    }

    assert(total == 40);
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
