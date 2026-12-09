const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day08.txt");

// Gets n from self-counting sequence
// https://mathworld.wolfram.com/Self-CountingSequence.html
fn nth(n: usize) usize {
    const num: f32 = @floatFromInt(8 * (n + 1) + 1);
    const result: f32 = @ceil((@sqrt(num) - 1) / 2);
    return @intFromFloat(result);
}

const Param = struct {
    seed: []const u8,
    start: usize,
    len: usize,

    pub fn fromString(str: []const u8) Param {
        var lines = tokenizeAny(u8, str, "\r\n");
        var seed = lines.next().?;
        var start = lines.next().?;
        var len = lines.next().?;

        return .{ .seed = seed[6..], .start = parseInt(usize, start[16..], 10) catch 0, .len = parseInt(u8, len[17..], 10) catch 0 };
    }

    pub fn generate(self: *const Param, offset: usize) ![]const u8 {
        const password: []u8 = try gpa.alloc(u8, self.len);
        errdefer gpa.free(password);

        for (0..self.len) |di| {
            const i = (self.start + offset) - 1 + di;
            const char = self.seed[self.seedIndex(i)];
            password[di] = char;
        }

        return password;
    }

    fn seedIndex(self: *const Param, index: usize) usize {
        if (index < self.seed.len) return index;

        const pattern = nth(index - self.seed.len);

        // Beginning index of the block is k(k-1)/2
        const blockStart: usize = @divTrunc(pattern * (pattern - 1), 2);

        const srcStart: usize = pattern - 1;
        const blockIndex: usize = (index - self.seed.len) - blockStart;

        return self.seedIndex(srcStart + (pattern - 1 - blockIndex));
    }
};

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    const param = Param.fromString(data);

    const r1 = try param.generate(0);
    defer gpa.free(r1);

    print("Part 1: {s}\n", .{r1});

    const r2 = try param.generate(100000000000000);
    defer gpa.free(r2);

    print("Part 2: {s}\n", .{r2});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    const testData =
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    ;

    const param = Param.fromString(testData);

    const pass = try param.generate(0);
    defer gpa.free(pass);

    assert(std.mem.eql(u8, pass, "dceacbed"));
}

test "part2" {
    const testData =
        \\Seed: abcde
        \\Password start: 60
        \\Password length: 8
    ;

    const param = Param.fromString(testData);

    const pass = try param.generate(100000000000000);
    defer gpa.free(pass);

    assert(std.mem.eql(u8, pass, "edebcaac"));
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
