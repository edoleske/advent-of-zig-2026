const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day12.txt");
const testData = @embedFile("data/day12.test.txt");

// To help debugging:
// T = "--"
// t = "╮╰"
// 9 = "##" dead-end
// 2 = "╯╭"

const Direction = enum {
    Left,
    Top,
    Right,
    Down,

    pub fn onEdge(self: *const Direction, size: usize, index: usize) bool {
        return switch (self.*) {
            .Left => index % size == 0,
            .Top => @divTrunc(index, size) == 0,
            .Right => index % size == size - 1,
            .Down => @divTrunc(index, size) == size - 1,
        };
    }

    pub fn getNeighbor(self: *const Direction, size: usize, index: usize) ?usize {
        if (self.onEdge(size, index)) return null;

        return switch (self.*) {
            .Left => index - 1,
            .Top => index - size,
            .Right => index + 1,
            .Down => index + size,
        };
    }

    pub fn opposite(self: *const Direction) Direction {
        return switch (self.*) {
            .Left => .Right,
            .Top => .Down,
            .Right => .Left,
            .Down => .Top,
        };
    }
};

const DistanceMap = struct {
    distances: std.AutoHashMapUnmanaged(struct { u8, Direction, Direction }, usize) = .empty,

    pub fn fromMundane(map: *const RoomMap) !DistanceMap {
        var m: DistanceMap = .{};

        var rooms = map.mundaneMap.iterator();
        while (rooms.next()) |e| {
            try pathfind(&m, map, e.key_ptr.*, e.value_ptr.*);
        }

        return m;
    }

    pub fn fromRecursive(map: *const RoomMap, previous: *const DistanceMap) !DistanceMap {
        var m: DistanceMap = .{};

        var rooms = map.recursiveMap.iterator();
        while (rooms.next()) |e| {
            const c = e.key_ptr.*;
            const str = e.value_ptr.*;

            // Dijkstra from each direction to get shortest paths
            for (std.enums.values(Direction)) |entrance| {
                var queue: std.Deque(usize) = .empty;
                defer queue.deinit(gpa);

                var visited: std.AutoHashMapUnmanaged(usize, struct { usize, Direction }) = .empty;
                defer visited.deinit(gpa);

                try queue.pushBack(gpa, map.doorIndices.get(entrance).?);
                try visited.put(gpa, map.doorIndices.get(entrance).?, .{ 0, entrance });

                while (queue.len > 0) {
                    const node = queue.popFront().?;
                    const path = visited.get(node).?;

                    for (std.enums.values(Direction)) |adj| {
                        if (adj == path.@"1") continue;
                        if (adj.getNeighbor(map.roomSize, node)) |neighbor| {
                            if (visited.contains(neighbor)) continue;

                            const weight = previous.*.distances.get(.{ str[node], path.@"1", adj }).?;
                            if (weight == 0) continue;

                            try queue.pushBack(gpa, neighbor);
                            try visited.put(gpa, neighbor, .{ path.@"0" + weight, adj.opposite() });
                        }
                    }
                }

                for (std.enums.values(Direction)) |exit| {
                    if (exit == entrance) continue;
                    const index = map.doorIndices.get(exit).?;

                    var length: usize = 0;
                    if (visited.get(index)) |l| {
                        if (l.@"0" > 0) {
                            if (previous.*.distances.get(.{ str[index], l.@"1", exit })) |lastLeg| {
                                if (lastLeg > 0) {
                                    length = l.@"0" + lastLeg;
                                }
                            }
                        }
                    }
                    try m.distances.put(gpa, .{ c, entrance, exit }, length);
                }
            }
        }

        return m;
    }

    pub fn deinit(self: *DistanceMap) void {
        self.distances.deinit(gpa);
    }

    fn pathfind(m: *DistanceMap, roomMap: *const RoomMap, c: u8, str: []const u8) !void {
        // Dijkstra from each direction to get shortest paths
        for (std.enums.values(Direction)) |entrance| {
            var queue: std.Deque(usize) = .empty;
            defer queue.deinit(gpa);

            var visited: std.AutoHashMapUnmanaged(usize, usize) = .empty;
            defer visited.deinit(gpa);

            try queue.pushBack(gpa, roomMap.doorIndices.get(entrance).?);
            try visited.put(gpa, roomMap.doorIndices.get(entrance).?, 0);

            while (queue.len > 0) {
                const node = queue.popFront().?;
                const d = visited.get(node).?;

                for (std.enums.values(Direction)) |adj| {
                    if (adj.getNeighbor(roomMap.roomSize, node)) |neighbor| {
                        if (visited.contains(neighbor) or str[neighbor] == '#') continue;

                        try queue.pushBack(gpa, neighbor);
                        try visited.put(gpa, neighbor, d + 1);
                    }
                }
            }

            for (std.enums.values(Direction)) |exit| {
                const index = roomMap.doorIndices.get(exit).?;
                const length = if (visited.get(index)) |l| l + 1 else 0;
                try m.distances.put(gpa, .{ c, entrance, exit }, length);
            }
        }
    }
};

const RoomMap = struct {
    mundaneMap: std.AutoHashMapUnmanaged(u8, []const u8) = .empty,
    recursiveMap: std.AutoHashMapUnmanaged(u8, []const u8) = .empty,
    roomSize: usize = 0,
    doorIndices: std.AutoHashMapUnmanaged(Direction, usize) = .empty,

    pub fn init(str: []const u8) !RoomMap {
        var map: RoomMap = .{};

        // Windows...
        const s = try std.mem.replaceOwned(u8, gpa, str, "\r", "");

        var rooms = tokenizeSeq(u8, s, "\n\n\n");
        while (rooms.next()) |roomStr| {
            const char = roomStr[6];
            const point = indexOf(u8, roomStr, '#').?;
            const recursiveStr = trim(u8, roomStr[9..point], "\n");
            const mundaneStr = trim(u8, roomStr[point..], "\n");

            if (map.roomSize == 0) map.roomSize = indexOf(u8, recursiveStr, '\n').?;
            try map.recursiveMap.put(gpa, char, try std.mem.replaceOwned(u8, gpa, recursiveStr, "\n", ""));
            try map.mundaneMap.put(gpa, char, try std.mem.replaceOwned(u8, gpa, mundaneStr, "\n", ""));
        }

        try map.createDoorIndices();

        return map;
    }

    pub fn deinit(self: *RoomMap) void {
        var mundaneIt = self.mundaneMap.valueIterator();
        while (mundaneIt.next()) |m| {
            gpa.free(m.*);
        }
        self.mundaneMap.deinit(gpa);

        var recursiveIt = self.recursiveMap.valueIterator();
        while (recursiveIt.next()) |r| {
            gpa.free(r.*);
        }
        self.recursiveMap.deinit(gpa);

        self.doorIndices.deinit(gpa);
    }

    pub fn createDoorIndices(self: *RoomMap) !void {
        const half = @divTrunc(self.roomSize, 2);
        try self.doorIndices.put(gpa, .Left, half * self.roomSize);
        try self.doorIndices.put(gpa, .Top, half);
        try self.doorIndices.put(gpa, .Right, half * self.roomSize + (self.roomSize - 1));
        try self.doorIndices.put(gpa, .Down, (self.roomSize - 1) * self.roomSize + half);
    }
};

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var roomMap = try RoomMap.init(data);
    defer roomMap.deinit();

    var base = try DistanceMap.fromMundane(&roomMap);
    defer base.deinit();

    var dm = try DistanceMap.fromRecursive(&roomMap, &base);
    defer dm.deinit();

    for (0..8) |_| {
        dm = try DistanceMap.fromRecursive(&roomMap, &dm);
    }
    const r1 = dm.distances.get(.{ 'T', .Left, .Right }).? - 1;
    print("Part 1: {}\n", .{r1});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    var roomMap = try RoomMap.init(testData);
    defer roomMap.deinit();

    var base = try DistanceMap.fromMundane(&roomMap);
    defer base.deinit();

    var dm = try DistanceMap.fromRecursive(&roomMap, &base);
    defer dm.deinit();
    assert(dm.distances.get(.{ 'T', .Left, .Right }).? - 1 == 40);

    for (0..8) |_| {
        dm = try DistanceMap.fromRecursive(&roomMap, &dm);
    }
    const withRecursion = dm.distances.get(.{ 'T', .Left, .Right }).? - 1;
    assert(withRecursion == 19472200);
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
