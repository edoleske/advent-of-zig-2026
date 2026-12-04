const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day04.txt");

fn getUniqueCharInSequence(seq: []const u8) usize {
    var it = tokenizeAny(u8, seq, "?\t\r\n");
    var seen: [256]bool = @splat(false);
    var count: usize = 0;

    while (it.next()) |t| {
        for (t) |c| {
            if (!seen[c]) {
                seen[c] = true;
                count += 1;
            }
        }
    }

    return count;
}

fn minimumSequenceInstructions(seq: []const u8) !usize {
    var len = getUniqueCharInSequence(seq);
    if (len < 2) return 1;

    while (len < seq.len) {
        var slice = try gpa.dupe(u8, seq[0..len]);
        defer gpa.free(slice);

        var valid = true;

        // Iterate through len-sized window of sequence to test if len works
        var it = std.mem.window(u8, seq, len, len);
        _ = it.next();
        window: while (it.next()) |win| {
            for (win, 0..) |c1, i| {
                const c2 = slice[i];

                // If different characters line up, len does not work
                if (c1 != '?' and c2 != '?' and c1 != c2) {
                    valid = false;
                    break :window;
                }

                // If window includes letter where initial slice has a '?'
                // replace in the initial slice to catch overlap in further windows
                if (c2 == '?' and c1 != '?') {
                    slice[i] = c1;
                }
            }
        }

        if (valid) break;
        len += 1;
    }

    return len;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var r1: usize = 0;

    var list: std.ArrayList([]const u8) = .empty;
    defer list.deinit(gpa);

    var it = tokenizeAny(u8, data, "\r\n");
    while (it.next()) |line| {
        const min = try minimumSequenceInstructions(line);
        r1 += min;

        try list.append(gpa, line);
    }

    print("Part 1: {}\n", .{r1});

    const line = try std.mem.join(gpa, "", list.items);
    const r2 = try minimumSequenceInstructions(line);
    print("Part 2: {}\n", .{r2});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    const testData =
        \\rgbrgbrgbr
        \\?rv
        \\o??v???y
        \\??bg?v??
        \\??b?????
        \\???
    ;

    var result: usize = 0;

    var it = tokenizeAny(u8, testData, "\r\n");
    while (it.next()) |line| {
        const min = try minimumSequenceInstructions(line);
        result += min;
    }

    assert(result == 16);
}

test "part2" {
    const testData =
        \\rro??
        \\?g
        \\?g???
        \\??r?????
        \\??g?
        \\??
        \\yy?v?o
        \\???v
        \\b?g??
        \\?y??v?or
        \\????r?o
        \\??
        \\?????
        \\?r??v?r
    ;

    var list: std.ArrayList([]const u8) = .empty;
    defer list.deinit(gpa);

    var it = std.mem.tokenizeAny(u8, testData, "\r\n");
    while (it.next()) |line| {
        try list.append(gpa, line);
    }

    const line = try std.mem.join(gpa, "", list.items);

    const result = try minimumSequenceInstructions(line);
    assert(result == 16);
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
