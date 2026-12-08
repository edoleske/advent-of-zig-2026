const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day08.txt");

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
};

fn part1(param: Param) ![]const u8 {
    var list: std.ArrayList(u8) = .empty;
    defer list.deinit(gpa);
    try list.appendSlice(gpa, param.seed);

    var i: usize = 1;
    while (list.items.len < param.start + param.len) : (i += 1) {
        const start = list.items.len;
        try list.appendSlice(gpa, list.items[i - 1 ..][0..i]);
        std.mem.reverse(u8, list.items[start..]);
    }

    return gpa.dupe(u8, list.items[param.start - 1 ..][0..param.len]);
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    const param = Param.fromString(data);

    const r1 = try part1(param);
    defer gpa.free(r1);

    print("Part 1: {s}\n", .{r1});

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

    const result = try part1(param);
    defer gpa.free(result);

    assert(std.mem.eql(u8, result, "dceacbed"));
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
