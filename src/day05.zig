const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day05.txt");
const testData = "[9] [*9] [/2] [1->9] [oct] [bksp]";

fn parseButtonList(str: []const u8) !std.ArrayList([]const u8) {
    var list: std.ArrayList([]const u8) = .empty;
    errdefer list.deinit(gpa);

    var it = tokenizeSca(u8, str, ' ');
    while (it.next()) |token| {
        try list.append(gpa, token);
    }

    return list;
}

fn applyButton(time: i32, button: []const u8) !i32 {
    if (std.mem.eql(u8, button, "[bksp]")) {
        return if (time > 10) @divTrunc(time, 10) else 0;
    }
    if (std.mem.eql(u8, button, "[oct]")) {
        var dec: i32 = time;
        var octal: i32 = 0;
        var place: i32 = 1;

        while (dec > 0) {
            const rem = @rem(dec, 8);
            octal += rem * place;
            dec = @divTrunc(dec, 8);
            place *= 10;
        }

        return octal;
    }
    if (std.mem.findScalar(u8, button, '*')) |pos| {
        const scale = try parseInt(i32, button[pos + 1 .. button.len - 1], 10);
        return time * scale;
    }
    if (std.mem.findScalar(u8, button, '/')) |pos| {
        const scale = try parseInt(i32, button[pos + 1 .. button.len - 1], 10);
        return @divTrunc(time, scale);
    }
    if (std.mem.findScalar(u8, button, '-')) |pos| {
        const a = button[pos - 1 .. pos];
        const b = button[pos + 2 .. pos + 3];

        const timeStr = try std.fmt.allocPrint(gpa, "{d}", .{time});
        defer gpa.free(timeStr);

        for (timeStr) |*c| {
            if (c.* == a[0]) {
                c.* = b[0];
            }
        }

        return try parseInt(i32, timeStr, 10);
    }

    const append = button[1] - '0';
    if (append > 9) unreachable;
    return time * 10 + append;
}

fn addUntilStop(seen: *std.AutoHashMapUnmanaged(i32, bool), n: i32, button: []const u8) !void {
    var time: i32 = n;

    while (time < 10000) {
        const next = try applyButton(time, button);

        if (next > 9999 or next == time or seen.contains(next)) {
            break;
        }

        try seen.put(gpa, next, false);
        time = next;
    }
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var list = try parseButtonList(data);
    defer list.deinit(gpa);

    var seen: std.AutoHashMapUnmanaged(i32, void) = .empty;
    defer seen.deinit(gpa);

    var it = try util.IndexPermutationsWithRepeat.init(list.items.len, 3);
    while (it.next()) |perm| {
        var time: i32 = 0;
        for (perm) |button| {
            const next = try applyButton(time, list.items[button]);
            time = if (next < 9999) next else time;
        }
        try seen.put(gpa, time, {});
    }

    var r1: i32 = 0;
    var keys = seen.keyIterator();
    while (keys.next()) |time| {
        r1 += time.*;
    }
    print("Part 1: {}\n", .{r1});

    var memo: std.AutoHashMapUnmanaged(i32, bool) = .empty;
    defer memo.deinit(gpa);
    try memo.put(gpa, 0, false);

    var tmp: std.ArrayList(i32) = .empty;
    defer tmp.deinit(gpa);

    var i: i32 = 1;
    while (i > 0) {
        i = 0;

        var memoKeys = memo.keyIterator();
        while (memoKeys.next()) |n| {
            if (memo.get(n.*) orelse false) continue;

            try tmp.append(gpa, n.*);

            try memo.put(gpa, n.*, true);
            i += 1;
        }

        for (tmp.items) |n| {
            for (list.items) |button| {
                try addUntilStop(&memo, n, button);
            }
        }
        tmp.clearRetainingCapacity();
    }

    var r2: i32 = 0;
    var keyIt = memo.keyIterator();
    while (keyIt.next()) |time| {
        r2 += time.*;
    }
    print("Part 2: {}\n", .{r2});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "applyButton" {
    var time: i32 = 0;
    time = try applyButton(time, "[9]");
    time = try applyButton(time, "[*9]");
    time = try applyButton(time, "[oct]");
    assert(time == 121);

    time = 0;
    time = try applyButton(time, "[9]");
    time = try applyButton(time, "[*9]");
    time = try applyButton(time, "[1->9]");
    assert(time == 89);
    time = try applyButton(time, "[bksp]");
    assert(time == 8);
    time = try applyButton(time, "[/2]");
    assert(time == 4);
}

test "part1" {
    var list = try parseButtonList(testData);
    defer list.deinit(gpa);

    var seen: std.AutoHashMapUnmanaged(i32, void) = .empty;
    defer seen.deinit(gpa);

    var it = try util.IndexPermutationsWithRepeat.init(list.items.len, 3);
    while (it.next()) |perm| {
        var time: i32 = 0;
        for (perm) |button| {
            const next = try applyButton(time, list.items[button]);
            time = if (next < 9999) next else time;
        }
        try seen.put(gpa, time, {});
    }

    var result: i32 = 0;
    var keys = seen.keyIterator();
    while (keys.next()) |time| {
        result += time.*;
    }

    print("Test 1: {}\n", .{result});
    assert(result == 4268);
}

test "part2" {
    var list = try parseButtonList(testData);
    defer list.deinit(gpa);

    var seen: std.AutoHashMapUnmanaged(i32, bool) = .empty;
    defer seen.deinit(gpa);
    try seen.put(gpa, 0, false);

    var tmp: std.ArrayList(i32) = .empty;
    defer tmp.deinit(gpa);

    var i: i32 = 1;
    while (i > 0) {
        i = 0;

        var it = seen.keyIterator();
        while (it.next()) |n| {
            if (seen.get(n.*) orelse false) continue;

            try tmp.append(gpa, n.*);

            try seen.put(gpa, n.*, true);
            i += 1;
        }

        for (tmp.items) |n| {
            for (list.items) |button| {
                try addUntilStop(&seen, n, button);
            }
        }
        tmp.clearRetainingCapacity();
    }

    var result: i32 = 0;
    var keys = seen.keyIterator();
    while (keys.next()) |time| {
        result += time.*;
    }

    print("Test 2: {}\n", .{result});
    assert(result == 35332647);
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
