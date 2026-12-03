const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day03.txt");

const TreeMap = struct {
    length: usize,
    trees: std.array_hash_map.Auto(usize, void),

    pub fn init(str: []const u8) !TreeMap {
        var newMap: ?TreeMap = null;

        var lines = std.mem.tokenizeAny(u8, str, "\r\n");

        var y: usize = 0;
        while (lines.next()) |line| {
            if (newMap == null) {
                newMap = .{
                    .length = line.len,
                    .trees = .empty,
                };
            }

            if (y >= newMap.?.length) {
                break;
            }

            for (line, 0..) |char, x| {
                if (char == '#') {
                    newMap.?.set(x, y, true);
                }
            }

            y += 1;
        }

        return newMap.?;
    }

    pub fn deinit(self: *TreeMap) void {
        self.trees.deinit(gpa);
    }

    pub inline fn get(self: *const TreeMap, x: usize, y: usize) bool {
        return self.trees.contains(y * self.length + x);
    }

    pub inline fn set(self: *TreeMap, x: usize, y: usize, value: bool) void {
        if (value) {
            self.trees.put(gpa, y * self.length + x, {}) catch {};
        } else {
            _ = self.trees.orderedRemove(y * self.length + x);
        }
    }

    pub fn printMap(self: *const TreeMap) void {
        for (0..self.length) |y| {
            for (0..self.length) |x| {
                const c: u8 = if (self.get(x, y)) '#' else '.';
                print("{c}", .{c});
            }
            print("\n", .{});
        }
    }
};

fn part1(map: *const TreeMap) usize {
    var result: usize = 0;

    for (map.trees.keys()) |index| {
        const y = index / map.length;
        const x = index - y * map.length;

        if (x + 1 >= map.length) continue;
        for ((x + 1)..map.length) |i| {
            if (!map.get(i, y)) continue;
            const delta = i - x;
            if (map.get(x, y + delta) and map.get(i, y + delta)) {
                result += 1;
            }
        }
    }

    return result;
}

fn part2(map: *const TreeMap) usize {
    var result: usize = 0;

    for (map.trees.keys(), 0..) |index, ki| {
        const y = index / map.length;
        const x = index - y * map.length;

        if (x + 1 >= map.length) continue;

        for (map.trees.keys()[ki + 1 ..]) |nextIndex| {
            const j = nextIndex / map.length;
            const i = nextIndex - j * map.length;

            if (i <= x) continue;

            const dx = i - x;
            const dy = j - y;

            if ((dx + y >= map.length) or (dx + j >= map.length) or (dy > x) or (dy > i)) {
                continue;
            }

            if (map.get(x - dy, y + dx) and map.get(i - dy, j + dx)) {
                result += 1;
            }
        }
    }

    return result;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var map = try TreeMap.init(data);
    defer map.deinit();

    const squareCount = part1(&map);
    print("Part 1: {}\n", .{squareCount});

    const allCount = part2(&map);
    print("Part 2: {}\n", .{allCount});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    const s1 =
        \\.##..
        \\.##.#
        \\.....
        \\#.##.
        \\..##.
    ;

    var m1 = try TreeMap.init(s1);
    defer m1.deinit();
    const r1 = part1(&m1);
    assert(r1 == 2);

    const s2 =
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    ;

    var m2 = try TreeMap.init(s2);
    defer m2.deinit();
    const r2 = part1(&m2);
    assert(r2 == 1);

    const s3 =
        \\#####
        \\#####
        \\#####
        \\#####
        \\#####
    ;

    var m3 = try TreeMap.init(s3);
    defer m3.deinit();
    const r3 = part1(&m3);
    assert(r3 == 30);
}

test "part2" {
    const s1 =
        \\..#....
        \\....#..
        \\.#....#
        \\...#...
        \\#....#.
        \\..#....
        \\....#..
    ;

    var m1 = try TreeMap.init(s1);
    defer m1.deinit();
    const r1 = part2(&m1);
    assert(r1 == 6);

    const s2 =
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    ;

    var m2 = try TreeMap.init(s2);
    defer m2.deinit();
    const r2 = part2(&m2);
    assert(r2 == 5);

    // TODO: Fix this test case. It seems like some squares aren't counted correctly.
    // const s3 =
    //     \\#####
    //     \\#####
    //     \\#####
    //     \\#####
    //     \\#####
    // ;

    // var m3 = try TreeMap.init(s3);
    // defer m3.deinit();
    // const r3 = part2(&m3);
    // print("{}\n", .{r3});
    // assert(r3 == 196);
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
