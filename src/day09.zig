const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day09.txt");

fn pointsRight(char: u8) bool {
    return switch (char) {
        'L', 'F', '-' => true,
        else => false,
    };
}

fn pointsLeft(char: u8) bool {
    return switch (char) {
        '7', 'J', '-' => true,
        else => false,
    };
}

fn pointsUp(char: u8) bool {
    return switch (char) {
        'L', 'J', '|' => true,
        else => false,
    };
}

fn pointsDown(char: u8) bool {
    return switch (char) {
        '7', 'F', '|' => true,
        else => false,
    };
}

const Board = struct {
    data: []u8,
    width: usize,
    height: usize,

    pub fn init(str: []const u8) !Board {
        var lines: std.ArrayList([]const u8) = .empty;
        defer lines.deinit(gpa);

        var it = tokenizeAny(u8, str, "\r\n");
        while (it.next()) |line| {
            try lines.append(gpa, line);
        }

        const d = try std.mem.join(gpa, "", lines.items);
        errdefer gpa.free(d);

        return .{ .data = d, .width = lines.items[0].len, .height = lines.items.len };
    }

    pub fn deinit(self: *Board) void {
        gpa.free(self.data);
    }

    pub fn copy(self: *const Board) !Board {
        const newData = try gpa.dupe(u8, self.data);
        errdefer gpa.free(newData);
        return .{ .data = newData, .width = self.width, .height = self.height };
    }

    pub fn display(self: *const Board) void {
        for (0..self.height) |row| {
            print("{s}\n", .{self.data[row * self.width ..][0..self.width]});
        }
        print("\n", .{});
    }

    pub fn propogate(self: *Board) usize {
        var changes: usize = 0;

        for (0..self.width * self.height) |i| {
            if (self.data[i] != '.') continue;

            if (self.fill(i)) |c| {
                self.data[i] = c;
                changes += 1;
            }
        }

        return changes;
    }

    pub fn fill(self: *const Board, i: usize) ?u8 {
        if (self.data[i] != '.') return null;
        const col = i % self.width;
        const row: usize = @divTrunc(i, self.width);

        const top = if (row == 0) '#' else self.data[i - self.width];
        const left = if (col == 0) '#' else self.data[i - 1];
        const bottom = if (row == self.height - 1) '#' else self.data[i + self.width];
        const right = if (col == self.width - 1) '#' else self.data[i + 1];

        const topOpen = switch (top) {
            '.', '|', 'F', '7' => true,
            else => false,
        };
        const leftOpen = switch (left) {
            '.', '-', 'F', 'L' => true,
            else => false,
        };
        const bottomOpen = switch (bottom) {
            '.', '|', 'J', 'L' => true,
            else => false,
        };
        const rightOpen = switch (right) {
            '.', '-', 'J', '7' => true,
            else => false,
        };

        const topKnown = top != '.';
        const leftKnown = left != '.';
        const bottomKnown = bottom != '.';
        const rightKnown = right != '.';

        var newChar: ?u8 = null;
        if (topOpen and bottomOpen) {
            if ((!leftOpen and !rightOpen) or (topKnown and bottomKnown)) newChar = '|';
        }
        if (leftOpen and rightOpen) {
            if ((!topOpen and !bottomOpen) or (leftKnown and rightKnown)) newChar = '-';
        }
        if (rightOpen and bottomOpen) {
            if ((!topOpen and !leftOpen) or (rightKnown and bottomKnown)) newChar = 'F';
        }
        if (leftOpen and bottomOpen) {
            if ((!topOpen and !rightOpen) or (leftKnown and bottomKnown)) newChar = '7';
        }
        if (rightOpen and topOpen) {
            if ((!bottomOpen and !leftOpen) or (rightKnown and topKnown)) newChar = 'L';
        }
        if (leftOpen and topOpen) {
            if ((!bottomOpen and !rightOpen) or (leftKnown and topKnown)) newChar = 'J';
        }

        return newChar;
    }

    pub fn isIncompleteLoop(self: *const Board, start: usize) !bool {
        if (indexOf(u8, self.data, '.') == null) return false;

        var visited: std.AutoHashMapUnmanaged(usize, void) = .empty;
        defer visited.deinit(gpa);

        var queue: std.Deque(usize) = .empty;
        defer queue.deinit(gpa);
        try queue.pushBack(gpa, start);

        while (queue.popFront()) |i| {
            if (visited.contains(i)) continue;
            try visited.put(gpa, i, {});

            const top = if (@divTrunc(i, self.width) == 0) '#' else self.data[i - self.width];
            const left = if (i % self.width == 0) '#' else self.data[i - 1];
            const bottom = if (@divTrunc(i, self.width) == self.height - 1) '#' else self.data[i + self.width];
            const right = if (i % self.width == self.width - 1) '#' else self.data[i + 1];

            const c = self.data[i];
            if ((pointsRight(c) and right == '.') or (pointsLeft(c) and left == '.') or (pointsDown(c) and bottom == '.') or (pointsUp(c) and top == '.')) return false;

            if (pointsRight(c)) {
                try queue.pushBack(gpa, i + 1);
            }
            if (pointsLeft(c)) {
                try queue.pushBack(gpa, i - 1);
            }
            if (pointsUp(c)) {
                try queue.pushBack(gpa, i - self.width);
            }
            if (pointsDown(c)) {
                try queue.pushBack(gpa, i + self.width);
            }
        }

        return true;
    }

    pub fn isClosedLoop(self: *const Board) !bool {
        var visited: std.AutoHashMapUnmanaged(usize, void) = .empty;
        defer visited.deinit(gpa);

        var queue: std.Deque(usize) = .empty;
        defer queue.deinit(gpa);
        try queue.pushBack(gpa, 0);

        while (queue.popFront()) |i| {
            if (visited.contains(i)) continue;
            try visited.put(gpa, i, {});

            const top = if (@divTrunc(i, self.width) == 0) '#' else self.data[i - self.width];
            const left = if (i % self.width == 0) '#' else self.data[i - 1];
            const bottom = if (@divTrunc(i, self.width) == self.height - 1) '#' else self.data[i + self.width];
            const right = if (i % self.width == self.width - 1) '#' else self.data[i + 1];

            const c = self.data[i];
            if (pointsRight(c)) {
                try queue.pushBack(gpa, i + 1);
            }
            if (pointsLeft(c)) {
                try queue.pushBack(gpa, i - 1);
            }
            if (pointsUp(c)) {
                try queue.pushBack(gpa, i - self.width);
            }
            if (pointsDown(c)) {
                try queue.pushBack(gpa, i + self.width);
            }

            if ((pointsRight(left) and !pointsLeft(c)) or (pointsLeft(right) and !pointsRight(c)) or (pointsUp(bottom) and !pointsDown(c)) or (pointsDown(top) and !pointsUp(c))) return false;
        }

        const walls = std.mem.count(u8, self.data, "#");
        return visited.size == (self.width * self.height) - walls;
    }

    pub fn totalPrintTime(self: *const Board) usize {
        var result: usize = 0;

        for (0..self.width * self.height) |i| {
            const char = self.data[i];
            const col = i % self.width;
            const row: usize = @divTrunc(i, self.width);

            if (Board.traceCost(char)) |cost| {
                const factor = 1 + row + col * 1000;
                result += cost * factor;
            }
        }

        return result;
    }

    fn traceCost(char: u8) ?usize {
        return switch (char) {
            '|' => 2,
            '-' => 3,
            'F' => 5,
            '7' => 7,
            'L' => 11,
            'J' => 13,
            else => null,
        };
    }
};

fn findNextLoopForced(board: *Board) !bool {
    var buffer: std.ArrayList(u8) = .empty;
    defer buffer.deinit(gpa);

    for (0..board.width * board.height) |i| {
        if (board.data[i] != '.') continue;

        buffer.clearRetainingCapacity();

        const top = if (@divTrunc(i, board.width) == 0) '#' else board.data[i - board.width];
        const left = if (i % board.width == 0) '#' else board.data[i - 1];
        const bottom = if (@divTrunc(i, board.width) == board.height - 1) '#' else board.data[i + board.width];
        const right = if (i % board.width == board.width - 1) '#' else board.data[i + 1];

        const topOpen = top == '.';
        const leftOpen = left == '.';
        const bottomOpen = bottom == '.';
        const rightOpen = right == '.';

        if ((pointsRight(left) and topOpen) or (pointsDown(top) and leftOpen)) try buffer.append(gpa, 'J');
        if ((pointsLeft(right) and topOpen) or (pointsDown(top) and rightOpen)) try buffer.append(gpa, 'L');
        if ((pointsUp(bottom) and topOpen) or (pointsDown(top) and bottomOpen)) try buffer.append(gpa, '|');
        if ((pointsLeft(right) and leftOpen) or (pointsRight(left) and rightOpen)) try buffer.append(gpa, '-');
        if ((pointsUp(bottom) and leftOpen) or (pointsRight(left) and bottomOpen)) try buffer.append(gpa, '7');
        if ((pointsLeft(right) and bottomOpen) or (pointsUp(bottom) and rightOpen)) try buffer.append(gpa, 'F');
        if (buffer.items.len != 2) continue;

        for (0..2) |j| {
            const option = buffer.items[j];
            const other = buffer.items[(j + 1) % 2];

            board.data[i] = option;

            var neighbor: usize = undefined;
            if (pointsDown(option) and bottom == '.') neighbor = i + board.width;
            if (pointsUp(option) and top == '.') neighbor = i - board.width;
            if (pointsLeft(option) and left == '.') neighbor = i - 1;
            if (pointsRight(option) and right == '.') neighbor = i + 1;

            if (board.fill(neighbor)) |c| {
                board.data[neighbor] = c;
                const invalid = try board.isIncompleteLoop(i);
                board.data[neighbor] = '.';

                if (invalid) {
                    board.data[i] = other;
                    return true;
                }
            }
            board.data[i] = '.';
        }
    }

    return false;
}

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var board = try Board.init(data);
    defer board.deinit();

    while (board.propogate() > 0) {}
    print("Part 1: {}\n", .{board.totalPrintTime()});

    while (indexOf(u8, board.data, '.') != null) {
        const changed = try findNextLoopForced(&board);
        if (!changed) break;

        while (board.propogate() > 0) {}
    }

    print("Part 2: {}\n", .{board.totalPrintTime()});

    const end = std.Io.Clock.now(.awake, io);
    print("{s}: {} ms\n", .{ @src().file, start.durationTo(end).toMilliseconds() });
}

test "board" {
    const str =
        \\F7F-.....7
        \\|||F..|L..
        \\..||FJL-..
        \\...LJF-..J
        \\L..7#L..-7
        \\F..JF-.F7|
        \\|F7#L..|||
        \\|||F...JLJ
        \\||||..---7
        \\LJLJL----J
    ;

    var board = try Board.init(str);
    defer board.deinit();

    assert(board.totalPrintTime() == 1853455);

    assert(!try board.isClosedLoop());

    const str2 =
        \\F-7#F7
        \\L7|FJ|
        \\FJLJFJ
        \\L7F7L7
        \\FJ|L7|
        \\L-J#LJ
    ;

    var board2 = try Board.init(str2);
    defer board2.deinit();

    assert(try board2.isClosedLoop());

    const str3 =
        \\F7..
        \\||..
        \\LJ..
    ;

    var board3 = try Board.init(str3);
    defer board3.deinit();

    assert(try board3.isIncompleteLoop(1));
}

test "part1" {
    const str =
        \\..........
        \\.|.F..|...
        \\..|....-..
        \\...L.F-..J
        \\L...#...-.
        \\.....-...|
        \\..7#L..|..
        \\|.........
        \\..||..-.-.
        \\..........
    ;

    var board = try Board.init(str);
    defer board.deinit();

    while (board.propogate() > 0) {}

    const expected = "F7F-.....7|||F..|L....||FJL-.....LJF-..JL..7#L..-7F..JF-.F7||F7#L..||||||F...JLJ||||..---7LJLJL----J";
    assert(std.mem.eql(u8, board.data, expected));

    assert(board.totalPrintTime() == 1853455);
}

test "part2" {
    const str =
        \\..........
        \\.|.F..|...
        \\..|....-..
        \\...L.F-..J
        \\L...#...-.
        \\.....-...|
        \\..7#L..|..
        \\|.........
        \\..||..-.-.
        \\..........
    ;

    var board = try Board.init(str);
    defer board.deinit();

    while (board.propogate() > 0) {}

    while (indexOf(u8, board.data, '.') != null) {
        const changed = try findNextLoopForced(&board);
        if (!changed) break;

        while (board.propogate() > 0) {}
    }

    assert(try board.isClosedLoop());
    assert(board.totalPrintTime() == 2663193);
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
