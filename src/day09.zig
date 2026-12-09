const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;

const util = @import("util.zig");
const gpa = util.gpa;

const data = @embedFile("data/day09.txt");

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

    pub fn display(self: *const Board) void {
        for (0..self.height) |row| {
            print("{s}\n", .{self.data[row * self.width ..][0..self.width]});
        }
        print("\n", .{});
    }

    pub fn fill(self: *Board) usize {
        var changes: usize = 0;

        for (0..self.height) |row| {
            for (0..self.width) |col| {
                const i = self.index(row, col);
                if (self.data[i] != '.') continue;

                const top = if (row == 0) '#' else self.data[self.index(row - 1, col)];
                const left = if (col == 0) '#' else self.data[self.index(row, col - 1)];
                const bottom = if (row == self.height - 1) '#' else self.data[self.index(row + 1, col)];
                const right = if (col == self.height - 1) '#' else self.data[self.index(row, col + 1)];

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

                if (newChar) |c| {
                    self.data[i] = c;
                    changes += 1;
                }
            }
        }

        return changes;
    }

    pub fn totalPrintTime(self: *const Board) usize {
        var result: usize = 0;

        for (0..self.height) |row| {
            for (0..self.width) |col| {
                const i = self.index(row, col);
                const char = self.data[i];

                if (Board.traceCost(char)) |cost| {
                    const factor = 1 + row + col * 1000;
                    result += cost * factor;
                }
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

    fn index(self: *const Board, row: usize, col: usize) usize {
        return row * self.width + col;
    }
};

pub fn main(ctx: std.process.Init) !void {
    const io = ctx.io;
    const start = std.Io.Clock.now(.awake, io);

    var board = try Board.init(data);
    defer board.deinit();

    while (board.fill() > 0) {}
    print("Part 1: {}\n", .{board.totalPrintTime()});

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

    while (board.fill() > 0) {}

    const expected = "F7F-.....7|||F..|L....||FJL-.....LJF-..JL..7#L..-7F..JF-.F7||F7#L..||||||F...JLJ||||..---7LJLJL----J";
    assert(std.mem.eql(u8, board.data, expected));

    assert(board.totalPrintTime() == 1853455);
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
