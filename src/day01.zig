const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const expect = std.testing.expect;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day01.txt");
const testData = @embedFile("data/day01.test.txt");

const ValueSortContext = struct {
    values: []u32,
    descending: bool = false,

    pub fn lessThan(ctx: @This(), a_index: usize, b_index: usize) bool {
        return if (ctx.descending) ctx.values[a_index] > ctx.values[b_index] else ctx.values[a_index] < ctx.values[b_index];
    }
};

fn parseMap(input: []const u8) !std.StringArrayHashMapUnmanaged(u32) {
    var map: std.StringArrayHashMapUnmanaged(u32) = .empty;
    errdefer map.deinit(gpa);

    var lines = std.mem.tokenizeAny(u8, input, "\r\n");
    while (lines.next()) |line| {
        const entry = try map.getOrPut(gpa, line);
        if (!entry.found_existing) {
            entry.value_ptr.* = 1;
        } else {
            entry.value_ptr.* += 1;
        }
    }

    return map;
}

fn part1(map: *std.StringArrayHashMapUnmanaged(u32)) !u32 {
    map.sort(ValueSortContext{ .values = map.values(), .descending = true });

    var it = map.iterator();
    var result: u32 = 1;
    for (0..3) |_| {
        const entry = it.next() orelse unreachable;
        result *= try parseInt(u32, entry.key_ptr.*, 10);
    }
    return result;
}

fn part2(map: *std.StringArrayHashMapUnmanaged(u32)) !u32 {
    map.sort(ValueSortContext{ .values = map.values(), .descending = false });

    var it = map.iterator();
    var result: u32 = 1;
    for (0..3) |_| {
        const entry = it.next() orelse unreachable;
        result *= try parseInt(u32, entry.key_ptr.*, 10);
    }
    return result;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var map = try parseMap(data);
    defer map.deinit(gpa);

    const mostCommon = try part1(&map);
    print("Part 1: {}\n", .{mostCommon});

    const leastCommon = try part2(&map);
    print("Part 2: {}\n", .{leastCommon});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    var map = try parseMap(testData);
    defer map.deinit(gpa);

    const result = try part1(&map);
    try expect(result == 186276);
}

test "part2" {
    var map = try parseMap(testData);
    defer map.deinit(gpa);

    const result = try part2(&map);
    try expect(result == 193050);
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
