const std = @import("std");

const max_size = 100_000_000;
var gpa_impl: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
const gpa = gpa_impl.allocator();

const Hash = std.crypto.hash.Md5;
const hashes_file = "template/hashes.bin";

fn instantiateTemplate(template: []const u8, day: u32) ![]const u8 {
    var list: std.ArrayList(u8) = .empty;
    errdefer list.deinit(gpa);

    try list.ensureTotalCapacity(gpa, template.len + 100);
    var rest: []const u8 = template;
    while (std.mem.indexOfScalar(u8, rest, '$')) |index| {
        try list.appendSlice(gpa, rest[0..index]);
        var buf: [2]u8 = undefined;
        try list.appendSlice(gpa, try std.fmt.bufPrint(&buf, "{d:0>2}", .{day}));
        rest = rest[index + 1 ..];
    }
    try list.appendSlice(gpa, rest);
    return list.toOwnedSlice(gpa);
}

fn readHashes(dir: std.Io.Dir, io: std.Io) !*[25][Hash.digest_length]u8 {
    const hash_bytes = dir.readFileAlloc(io, hashes_file, gpa, .limited(25 * Hash.digest_length + 1)) catch |err| switch (err) {
        error.FileTooBig => return error.InvalidFormat,
        else => |e| return e,
    };
    errdefer gpa.free(hash_bytes);

    if (hash_bytes.len != 25 * Hash.digest_length)
        return error.InvalidFormat;

    return @ptrCast(hash_bytes.ptr);
}

pub fn main() !void {
    var threaded: std.Io.Threaded = .init(gpa, .{});
    defer threaded.deinit();
    const io = threaded.io();
    const dir = std.Io.Dir.cwd();

    const template = try dir.readFileAlloc(io, "template/template.zig", gpa, .limited(max_size));

    const hashes: *[25][Hash.digest_length]u8 = readHashes(dir, io) catch |err| switch (err) {
        error.FileNotFound => blk: {
            std.debug.print("{s} doesn't exist, will assume all files have been modified.\nDelete src/dayXX.zig and rerun `zig build generate` to regenerate it.\n", .{hashes_file});
            const mem = try gpa.create([25][Hash.digest_length]u8);
            @memset(std.mem.sliceAsBytes(mem), 0);
            break :blk mem;
        },
        error.InvalidFormat => {
            std.debug.print("{s} is corrupted, delete it to silence this warning and assume all days have been modified.\n", .{hashes_file});
            std.process.exit(1);
        },
        else => |e| {
            std.debug.print("Failed to open {s}: {}\n", .{ hashes_file, e });
            return e;
        },
    };

    var skipped_any = false;
    var updated_hashes = false;
    var day: u32 = 1;
    while (day <= 25) : (day += 1) {
        const filename = try std.fmt.allocPrint(gpa, "src/day{d:0>2}.zig", .{day});
        defer gpa.free(filename);

        const old_contents: ?[]u8 = dir.readFileAlloc(io, filename, gpa, .limited(max_size)) catch |err| switch (err) {
            error.FileNotFound => null,
            error.StreamTooLong => {
                std.debug.print("Skipping modified day {s}\n", .{filename});
                skipped_any = true;
                continue;
            },
            else => |e| return e,
        };
        defer if (old_contents) |contents| gpa.free(contents);

        const new_file = old_contents == null;
        var regenerate = new_file;
        if (old_contents) |contents| {
            var hash: [Hash.digest_length]u8 = undefined;
            Hash.hash(contents, &hash, .{});
            regenerate = std.mem.eql(u8, &hash, &hashes[day - 1]);
        }

        if (regenerate) {
            const text = try instantiateTemplate(template, day);
            defer gpa.free(text);

            Hash.hash(text, &hashes[day - 1], .{});
            updated_hashes = true;

            const file = try dir.createFile(io, filename, .{});
            defer file.close(io);
            try file.writeStreamingAll(io, text);

            if (new_file) {
                std.debug.print("Creating new file {s} from template.\n", .{filename});
            } else {
                std.debug.print("Updated {s}\n", .{filename});
            }
        } else {
            std.debug.print("Skipping modified day {s}\n", .{filename});
            skipped_any = true;
        }
    }

    if (updated_hashes) {
        try dir.writeFile(io, .{
            .sub_path = hashes_file,
            .data = std.mem.asBytes(hashes),
        });
        if (skipped_any) {
            std.debug.print("Some days were skipped. Delete them to force regeneration.\n", .{});
        }
    } else {
        std.debug.print("No updates made, all days were modified. Delete src/dayXX.zig to force regeneration.\n", .{});
    }
}
