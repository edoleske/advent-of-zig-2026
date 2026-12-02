const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day02.txt");

const pattern = "roygbv";

fn distanceFrom(a: usize, b: usize) usize {
    return if (a == b) 6 else if (a < b) b - a else 6 - (a - b);
}

fn simulateProgram(program: []const u8) u32 {
    var startIndex: usize = 0;
    var distance: u32 = 0;

    for (program) |step| {
        const i = indexOf(u8, pattern, step) orelse unreachable;
        const delta = distanceFrom(startIndex, i);
        distance += @truncate(delta);
        startIndex = i;
    }

    return distance;
}

fn optimizeProgram(program: []const u8) usize {
    var counts = [_]usize{ 0, 0, 0, 0, 0, 0 };
    for (program) |step| {
        const i = indexOf(u8, pattern, step) orelse unreachable;
        counts[i] += 1;
    }

    var distance: usize = counts[0] * 6;
    var next: usize = 5;
    for (0..5) |i| {
        if (counts[5 - i] == 0) {
            next -= 1;
            continue;
        }

        const delta = next + (counts[5 - i] - 1) * 6;
        distance += delta;

        next = 5;
    }

    return distance;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    const r1 = simulateProgram(data);
    print("Part 1: {}\n", .{r1});

    const r2 = optimizeProgram(data);
    print("Part 2: {}\n", .{r2});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    const p1 = "obbvb";
    const r1 = simulateProgram(p1);
    assert(r1 == 16);

    const p2 = "roygbv";
    const r2 = simulateProgram(p2);
    assert(r2 == 11);

    const p3 = "vbgyor";
    const r3 = simulateProgram(p3);
    assert(r3 == 30);

    const p4 = "vvvvvv";
    const r4 = simulateProgram(p4);
    assert(r4 == 35);
}

test "part2" {
    const p1 = "rybryb";
    const r1 = optimizeProgram(p1);
    assert(r1 == 32);

    const p2 = "vrvbvg";
    const r2 = optimizeProgram(p2);
    assert(r2 == 33);

    const p3 = "groovyyoyo";
    const r3 = optimizeProgram(p3);
    assert(r3 == 55);

    const p4 = "roygbvroygbvroygbv";
    const r4 = optimizeProgram(p4);
    assert(r4 == 103);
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
