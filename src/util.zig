const std = @import("std");
const Allocator = std.mem.Allocator;
const List = std.ArrayList;
const Map = std.AutoHashMap;
const StrMap = std.StringHashMap;
const BitSet = std.DynamicBitSet;
const Str = []const u8;

var gpa_impl: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
pub const gpa = gpa_impl.allocator();

// Add utility functions here
pub const IndexPermutationsWithRepeat = struct {
    indices: []usize,
    n: usize,
    first: bool = true,
    done: bool = false,

    pub fn init(n: usize, k: usize) !IndexPermutationsWithRepeat {
        const indices = try gpa.alloc(usize, k);
        @memset(indices, 0);

        return .{ .indices = indices, .n = n, .done = (n == 0 and k > 0) };
    }

    pub fn deinit(self: *IndexPermutationsWithRepeat) void {
        gpa.free(self.indices);
    }

    pub fn next(self: *IndexPermutationsWithRepeat) ?[]const usize {
        if (self.done) return null;

        if (self.first) {
            self.first = false;
            return self.indices;
        }

        var i = self.indices.len;
        while (i > 0) {
            i -= 1;
            self.indices[i] += 1;
            if (self.indices[i] < self.n) {
                return self.indices;
            }
            self.indices[i] = 0;
        }

        self.done = true;
        return null;
    }
};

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
