const std = @import("std");
const Build = std.Build;
const CompileStep = std.Build.Step.Compile;
const ResolvedTarget = std.Build.ResolvedTarget;
const Optimize = std.builtin.Optimize;

const Translator = @import("translate_c").Translator;

/// set this to true to link libc
const should_link_libc = false;

const required_zig_version = std.SemanticVersion.parse("0.17.0") catch unreachable;

fn linkObject(b: *Build, obj: *CompileStep) void {
    _ = b;
    _ = obj;

    // Add linking for packages or third party libraries here
}

fn makeModule(b: *Build, file: []const u8, target: ?ResolvedTarget, mode: ?Optimize) *std.Build.Module {
    return b.createModule(.{ .root_source_file = b.path(file), .target = target, .optimize = mode, .link_libc = if (should_link_libc) true else null });
}

pub fn build(b: *Build) void {
    if (comptime @import("builtin").zig_version.order(required_zig_version) == .lt) {
        std.debug.print("Warning: Your version of Zig too old. You will need to download a newer build\n", .{});
        std.process.exit(1);
    }

    const target = b.standardTargetOptions(.{});
    const mode = b.standardOptimizeOption(.{});

    const translate_c = b.dependency("translate_c", .{});

    const install_all = b.step("install_all", "Install all days");
    const run_all = b.step("run_all", "Run all days");

    const generate = b.step("generate", "Generate stub files from template/template.zig");
    const build_generate = b.addExecutable(.{ .name = "generate", .root_module = makeModule(b, "template/generate.zig", target, .ReleaseSafe) });

    const run_generate = b.addRunArtifact(build_generate);
    run_generate.setCwd(b.path("")); // This could probably be done in a more idiomatic way
    generate.dependOn(&run_generate.step);

    // Set up an exe for each day
    var day: u32 = 1;
    while (day <= 25) : (day += 1) {
        const dayString = b.fmt("day{:0>2}", .{day});
        const zigFile = b.fmt("src/{s}.zig", .{dayString});

        const exe = b.addExecutable(.{ .name = dayString, .root_module = makeModule(b, zigFile, target, mode) });
        const build_test = b.addTest(.{ .root_module = makeModule(b, zigFile, target, mode) });

        if (day == 7) {
            const header: Translator = .init(translate_c, .{ .c_source_file = b.path("src/z.h"), .target = target, .optimize = mode, .default_init = false, .warnings = .@"error" });
            exe.root_module.addImport("z", header.mod);
            exe.root_module.linkSystemLibrary("z3", .{});
            build_test.root_module.addImport("z", header.mod);
            build_test.root_module.linkSystemLibrary("z3", .{});
        }

        linkObject(b, exe);
        linkObject(b, build_test);

        const install_cmd = b.addInstallArtifact(exe, .{});

        const run_test = b.addRunArtifact(build_test);

        {
            const step_key = b.fmt("install_{s}", .{dayString});
            const step_desc = b.fmt("Install {s}.exe", .{dayString});
            const install_step = b.step(step_key, step_desc);
            install_step.dependOn(&install_cmd.step);
            install_all.dependOn(&install_cmd.step);
        }

        {
            const step_key = b.fmt("test_{s}", .{dayString});
            const step_desc = b.fmt("Run tests in {s}", .{zigFile});
            const step = b.step(step_key, step_desc);
            step.dependOn(&run_test.step);
        }

        const run_cmd = b.addRunArtifact(exe);
        run_cmd.addPassthruArgs();

        const run_desc = b.fmt("Run {s}", .{dayString});
        const run_step = b.step(dayString, run_desc);
        run_step.dependOn(&run_cmd.step);
        run_all.dependOn(&run_cmd.step);
    }

    // Set up tests for util.zig
    {
        const test_util = b.step("test_util", "Run tests in util.zig");
        const test_cmd = b.addTest(.{ .root_module = makeModule(b, "src/util.zig", target, mode) });
        linkObject(b, test_cmd);
        test_util.dependOn(&test_cmd.step);
    }

    // Set up all tests contained in test_all.zig
    const test_all = b.step("test", "Run all tests");
    const all_tests = b.addTest(.{ .root_module = makeModule(b, "src/test_all.zig", target, mode) });
    const run_all_tests = b.addRunArtifact(all_tests);
    test_all.dependOn(&run_all_tests.step);
}
