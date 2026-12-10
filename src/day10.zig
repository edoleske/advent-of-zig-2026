const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day10.txt");
const testData = @embedFile("data/day10.test.txt");

const Region = struct {
    data: []const u8,
    width: usize,
    height: usize,

    pub fn deinit(self: *Region) void {
        gpa.free(self.data);
    }

    pub fn display(self: *const Region) void {
        for (0..self.height) |i| {
            print("{s}\n", .{self.data[i * self.width ..][0..self.width]});
        }
        print("\n", .{});
    }

    pub fn minSteps(self: *const Region) !usize {
        var result: usize = 0;

        for (0..self.height) |row| {
            for (0..self.width) |col| {
                if (self.data[row * self.width + col] != '@') continue;
                result += try self.pathfind(row, col);
            }
        }

        return result;
    }

    fn pathfind(self: *const Region, row: usize, col: usize) !usize {
        var queue: std.Deque(usize) = .empty;
        defer queue.deinit(gpa);
        try queue.pushBack(gpa, row * self.width + col);

        var map: std.AutoHashMapUnmanaged(usize, usize) = .empty;
        defer map.deinit(gpa);
        try map.put(gpa, row * self.width + col, 0);

        while (queue.len > 0) {
            const node = queue.popFront().?;

            for ([_]usize{ node - 1, node + 1, node - self.width, node + self.width }) |neighbor| {
                if (self.data[neighbor] == '#' or map.contains(neighbor)) continue;
                if (self.data[neighbor] == 'S') return map.get(node).? + 1;

                try queue.pushBack(gpa, neighbor);
                try map.put(gpa, neighbor, map.get(node).? + 1);
            }
        }

        unreachable;
    }
};

fn parseRegions(str: []const u8) !std.ArrayList(Region) {
    var regions: std.ArrayList(Region) = .empty;
    errdefer regions.deinit(gpa);

    var width: ?usize = null;
    var buffer: std.ArrayList([]const u8) = .empty;
    defer buffer.deinit(gpa);

    var lines = tokenizeAny(u8, str, "\r\n");
    while (lines.next()) |line| {
        try buffer.append(gpa, line);

        if (std.mem.allEqual(u8, line, '#') and width != null) {
            var region: Region = .{ .data = try std.mem.join(gpa, "", buffer.items), .width = width.?, .height = buffer.items.len };
            errdefer region.deinit();

            try regions.append(gpa, region);

            width = null;
            buffer.clearAndFree(gpa);
        } else if (width == null) {
            width = line.len;
        }
    }

    return regions;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var regions = try parseRegions(data);
    defer {
        for (regions.items) |*region| {
            region.deinit();
        }
        regions.deinit(gpa);
    }

    var r1: usize = 1;
    for (regions.items) |region| {
        const steps = try region.minSteps();
        r1 *= steps;
    }

    print("Part 1: {}\n", .{r1});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    var regions = try parseRegions(testData);
    defer {
        for (regions.items) |*region| {
            region.deinit();
        }
        regions.deinit(gpa);
    }

    var result: usize = 1;
    for (regions.items) |region| {
        const steps = try region.minSteps();
        result *= steps;
    }
    assert(result == 48384);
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
