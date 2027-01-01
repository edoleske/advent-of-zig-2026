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
    goalRow: usize,
    goalCol: usize,

    pub fn deinit(self: *Region) void {
        gpa.free(self.data);
    }

    pub fn display(self: *const Region) void {
        for (0..self.height) |i| {
            print("{s}\n", .{self.data[i * self.width ..][0..self.width]});
        }
        print("\n", .{});
    }

    pub fn goalDistance(self: *const Region, index: usize) usize {
        const horizontal = self.goalCol - index % self.width % (self.goalCol + 1);
        const vertical = if (index < self.goalCol * self.width) self.goalRow - @divTrunc(index, self.width) else 0;
        return horizontal + vertical;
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

    pub fn getPositions(self: *const Region, char: u8) !State {
        var indices: List(usize) = .empty;
        errdefer indices.deinit(gpa);

        for (0..self.data.len) |i| {
            if (self.data[i] == char) try indices.append(gpa, i);
        }

        return indices.toOwnedSlice(gpa);
    }
};

fn parseRegions(str: []const u8) !List(Region) {
    var regions: List(Region) = .empty;
    errdefer regions.deinit(gpa);

    var width: ?usize = null;
    var buffer: List([]const u8) = .empty;
    defer buffer.deinit(gpa);

    var lines = tokenizeAny(u8, str, "\r\n");
    while (lines.next()) |line| {
        try buffer.append(gpa, line);

        if (std.mem.allEqual(u8, line, '#') and width != null) {
            const slice = try std.mem.join(gpa, "", buffer.items);
            const goal = indexOf(u8, slice, 'S').?;

            var region: Region = .{ .data = slice, .width = width.?, .height = buffer.items.len, .goalRow = @divTrunc(goal, width.?), .goalCol = goal % width.? };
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

const State = []const usize;

const StateContext = struct {
    pub fn hash(self: @This(), state: State) u64 {
        _ = self;

        var hasher = std.hash.Wyhash.init(0);
        std.hash.autoHashStrat(&hasher, state, .Deep);
        return hasher.final();
    }

    pub fn eql(self: @This(), a: State, b: State) bool {
        _ = self;
        return std.mem.eql(usize, a, b);
    }
};

const Node = struct {
    state: State,
    steps: u32,
    f: u32,

    pub fn init(region: *const Region, state: State, steps: u32) Node {
        var cost: u32 = 0;

        for (state) |i| {
            const distance: u32 = @truncate(region.goalDistance(i));
            if (distance > cost) cost = distance;
        }

        return .{ .state = state, .steps = steps, .f = cost };
    }
};

fn heuristic(_: void, a: Node, b: Node) std.math.Order {
    return std.math.order(a.steps + a.f, b.steps + b.f);
}

fn jointPathfind(region: *const Region) !?u32 {
    var arena: std.heap.ArenaAllocator = .init(std.heap.page_allocator);
    defer arena.deinit();
    const aa = arena.allocator();

    const start = try region.getPositions('@');
    defer gpa.free(start);

    const goals = try region.getPositions('S');
    defer gpa.free(goals);

    var queue: std.PriorityQueue(Node, void, heuristic) = .empty;
    defer queue.deinit(aa);

    const startCopy = try aa.dupe(usize, start);
    try queue.push(aa, Node.init(region, startCopy, 0));

    var visited: std.HashMapUnmanaged(State, u32, StateContext, std.hash_map.default_max_load_percentage) = .empty;
    defer visited.deinit(aa);

    var buffer: List(usize) = .empty;
    defer buffer.deinit(aa);

    while (queue.pop()) |node| {
        if (std.mem.eql(usize, node.state, goals)) return node.steps;

        for ([_]i32{ 1, -1, @intCast(region.width), -@as(i32, @intCast(region.width)) }) |offset| {
            buffer.clearRetainingCapacity();
            for (node.state) |i| {
                const neighbor: usize = @intCast(@as(i32, @intCast(i)) + offset);
                const newPos = if (region.data[neighbor] == '#') i else neighbor;
                try buffer.append(aa, newPos);
            }

            const newCost = node.steps + 1;
            if (visited.getEntry(buffer.items)) |e| {
                if (node.steps + 1 >= e.value_ptr.*) continue;
                e.value_ptr.* = newCost;
                try queue.push(aa, Node.init(region, e.key_ptr.*, newCost));
            } else {
                const neighborState = try aa.dupe(usize, buffer.items);
                try visited.put(aa, neighborState, newCost);
                try queue.push(aa, Node.init(region, neighborState, newCost));
            }
        }
    }

    return visited.get(goals);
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

    var r2: u32 = 1;
    for (regions.items) |region| {
        const distance = try jointPathfind(&region);

        r2 *= distance.?;
    }

    print("Part 2: {}\n", .{r2});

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

test "part2" {
    var regions = try parseRegions(testData);
    defer {
        for (regions.items) |*region| {
            region.deinit();
        }
        regions.deinit(gpa);
    }

    var result: u32 = 1;
    for (regions.items) |region| {
        const distance = try jointPathfind(&region);

        result *= distance.?;
    }

    assert(result == 11424);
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
