const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day06.txt");
const testData = @embedFile("data/day06.test.txt");

const Graph = struct {
    data: std.AutoHashMapUnmanaged(i32, std.AutoHashMapUnmanaged(i32, void)) = .empty,

    pub fn init() Graph {
        return .{};
    }

    pub fn deinit(self: *Graph) void {
        var it = self.data.valueIterator();
        while (it.next()) |map| {
            map.deinit(gpa);
        }

        self.data.deinit(gpa);
    }

    pub fn clone(self: *const Graph) !Graph {
        var cloned = try self.data.clone(gpa);
        errdefer cloned.deinit(gpa);

        var it = cloned.iterator();
        while (it.next()) |entry| {
            entry.value_ptr.* = try entry.value_ptr.clone(gpa);
        }

        return .{ .data = cloned };
    }

    pub fn addEdge(self: *Graph, a: i32, b: i32) !void {
        if (!self.data.contains(a)) {
            try self.data.put(gpa, a, .empty);
        }

        if (!self.data.contains(b)) {
            try self.data.put(gpa, b, .empty);
        }

        try self.data.getPtr(a).?.put(gpa, b, {});
        try self.data.getPtr(b).?.put(gpa, a, {});
    }

    pub fn removeNode(self: *Graph, key: i32) void {
        _ = self.data.remove(key);

        var it = self.data.valueIterator();
        while (it.next()) |map| {
            if (map.contains(key)) {
                _ = map.remove(key);
            }
        }
    }

    pub fn getFirstKey(self: *const Graph) i32 {
        if (self.data.count() < 1) return 0;

        var keyIt = self.data.keyIterator();
        const value = keyIt.next().?.*;
        return value;
    }

    pub fn edgeCount(self: *const Graph, key: i32) usize {
        return self.data.get(key).?.count();
    }

    pub fn printGraph(self: *const Graph) void {
        var outerIt = self.data.iterator();
        while (outerIt.next()) |e| {
            const k = e.key_ptr.*;
            print("{} - ", .{k});

            var innerIt = e.value_ptr.*.keyIterator();
            while (innerIt.next()) |v| {
                print("{d},", .{v.*});
            }

            print("\n", .{});
        }
        print("\n", .{});
    }

    pub fn buildGrid(self: *const Graph) ![40][40]i32 {
        var arr: [40][40]i32 = @splat(@splat(0));

        var firstCorner: i32 = 0;
        var it = self.data.iterator();
        while (it.next()) |e| {
            if (e.value_ptr.*.count() == 2) {
                firstCorner = e.key_ptr.*;
                break;
            }
        }

        var seen: std.AutoHashMapUnmanaged(i32, void) = .empty;
        defer seen.deinit(gpa);
        try seen.put(gpa, firstCorner, {});
        arr[0][0] = firstCorner;

        var tmpIt = self.data.get(firstCorner).?.keyIterator();
        var node = tmpIt.next().?.*;

        for (1..40) |i| {
            try seen.put(gpa, node, {});
            arr[0][i] = node;

            tmpIt = self.data.get(node).?.keyIterator();
            while (tmpIt.next()) |neighbor| {
                if (!seen.contains(neighbor.*) and self.edgeCount(neighbor.*) < 4) {
                    node = neighbor.*;
                }
            }
        }

        for (1..40) |i| {
            try seen.put(gpa, node, {});
            arr[i][39] = node;

            tmpIt = self.data.get(node).?.keyIterator();
            while (tmpIt.next()) |neighbor| {
                if (!seen.contains(neighbor.*) and self.edgeCount(neighbor.*) < 4) {
                    node = neighbor.*;
                }
            }
        }

        for (1..40) |i| {
            try seen.put(gpa, node, {});
            arr[39][39 - i] = node;

            tmpIt = self.data.get(node).?.keyIterator();
            while (tmpIt.next()) |neighbor| {
                if (!seen.contains(neighbor.*) and self.edgeCount(neighbor.*) < 4) {
                    node = neighbor.*;
                }
            }
        }

        for (1..39) |i| {
            try seen.put(gpa, node, {});
            arr[39 - i][0] = node;

            tmpIt = self.data.get(node).?.keyIterator();
            while (tmpIt.next()) |neighbor| {
                if (!seen.contains(neighbor.*) and self.edgeCount(neighbor.*) < 4) {
                    node = neighbor.*;
                }
            }
        }

        for (0..39) |j| {
            for (1..39) |i| {
                var neighbors = self.data.get(arr[j][i]).?.keyIterator();
                while (neighbors.next()) |neighbor| {
                    const above = if (j == 0) true else neighbor.* != arr[j - 1][i];
                    if (neighbor.* != arr[j][i - 1] and neighbor.* != arr[j][i + 1] and above) {
                        arr[j + 1][i] = neighbor.*;
                        break;
                    }
                }
            }
        }

        return arr;
    }
};

fn parseGraph(str: []const u8) !Graph {
    var graph = Graph.init();
    errdefer graph.deinit();

    var lines = tokenizeAny(u8, str, "\r\n");
    while (lines.next()) |line| {
        var tokens = splitSca(u8, line, '-');
        const baseToken = tokens.next() orelse unreachable;
        const edgesToken = tokens.next() orelse unreachable;

        const a = try parseInt(i32, baseToken, 10);
        var edges = splitSca(u8, edgesToken, ',');
        while (edges.next()) |edge| {
            const b = try parseInt(i32, edge, 10);
            try graph.addEdge(a, b);
        }
    }

    return graph;
}

fn removeOuterRing(graph: *Graph) !void {
    var firstCorner: i32 = undefined;
    var it = graph.data.keyIterator();
    while (it.next()) |k| {
        if (graph.edgeCount(k.*) == 2) {
            firstCorner = k.*;
            break;
        }
    }

    var seen: std.AutoHashMapUnmanaged(i32, void) = .empty;
    defer seen.deinit(gpa);
    try seen.put(gpa, firstCorner, {});

    var edgeIt = graph.data.get(firstCorner).?.keyIterator();
    var node = edgeIt.next().?.*;
    try seen.put(gpa, node, {});

    var changeMade = true;
    while (changeMade) {
        changeMade = false;

        var nextIt = graph.data.get(node).?.keyIterator();
        while (nextIt.next()) |edge| {
            if (graph.edgeCount(edge.*) < 4 and !seen.contains(edge.*)) {
                changeMade = true;
                node = edge.*;
                try seen.put(gpa, edge.*, {});
                break;
            }
        }
    }

    var seenIt = seen.keyIterator();
    while (seenIt.next()) |n| {
        graph.removeNode(n.*);
    }
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var graph = try parseGraph(data);
    defer graph.deinit();

    var g1 = try graph.clone();
    defer g1.deinit();

    while (graph.data.count() > 1) {
        try removeOuterRing(&graph);
    }

    const remaining = graph.getFirstKey();
    print("Part 1: {}\n", .{remaining});

    // Printing this array was what allowed me to actually solve this
    // TODO: Make this work more generally, the arithmetic is a hack that only works in this case
    const arr = try g1.buildGrid();

    var dx: i32 = 0;
    var dy: i32 = 0;

    o1: for (0..40) |j| {
        for (0..40) |i| {
            if (arr[j][i] == 1) {
                dx = @intCast(j);
                dy = @intCast(i);
                break :o1;
            }
        }
    }

    o2: for (0..40) |j| {
        for (0..40) |i| {
            if (arr[j][i] == 2026) {
                const ii: i32 = @intCast(i);
                const ij: i32 = @intCast(j);
                print("Part 2: {},{}\n", .{ 47 - (ij - dx), 30 + (ii - dy) });
                break :o2;
            }
        }
    }

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "part1" {
    var graph = try parseGraph(testData);
    defer graph.deinit();

    while (graph.data.count() > 1) {
        try removeOuterRing(&graph);
    }

    const remaining = graph.getFirstKey();
    print("Test 1: {}\n", .{remaining});
    assert(remaining == 6);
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
const find = std.mem.find;
const findScalar = std.mem.findScalar;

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
