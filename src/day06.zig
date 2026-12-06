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

    while (graph.data.count() > 1) {
        try removeOuterRing(&graph);
    }

    const remaining = graph.getFirstKey();
    print("Part 1: {}\n", .{remaining});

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
