// SPDX-License-Identifier: MPL-2.0

const std = @import("std");

/// One `zig build test` invocation covers every supported build mode. The
/// optimize mode belongs to the module, so each entry gets its own module.
const test_modes = [_]std.lang.Optimize{ .debug, .safe, .fast, .small };

/// Modes where safety checks, including the pointer guard, are enforced.
const safety_modes = [_]std.lang.Optimize{ .debug, .safe };

const CompileErrorCase = struct {
    name: []const u8,
    path: []const u8,
    message: []const u8,
    /// Ownership-type fixtures import the narrower module so their expected
    /// failure is isolated from the rest of the package root.
    import: enum { poolside, ownership } = .poolside,
};

/// Invalid configurations belong in dedicated fixtures. Placing them in
/// ordinary test blocks would stop the test artifact from building at all.
const compile_error_cases = [_]CompileErrorCase{
    .{
        .name = "zero_chunk_len",
        .path = "test/compile_errors/zero_chunk_len.zig",
        .message = "poolside chunk_len must be greater than zero",
    },
    .{
        .name = "generation_bits_too_small",
        .path = "test/compile_errors/generation_bits_too_small.zig",
        .message = "poolside generation_bits must be between 2 and 64",
    },
    .{
        .name = "generation_bits_too_large",
        .path = "test/compile_errors/generation_bits_too_large.zig",
        .message = "poolside generation_bits must be between 2 and 64",
    },
    .{
        .name = "owned_zero_chunk_len",
        .path = "test/compile_errors/owned_zero_chunk_len.zig",
        .message = "poolside chunk_len must be greater than zero",
    },
    .{
        .name = "owned_generation_bits_too_small",
        .path = "test/compile_errors/owned_generation_bits_too_small.zig",
        .message = "poolside generation_bits must be between 2 and 64",
    },
    .{
        .name = "owned_generation_bits_too_large",
        .path = "test/compile_errors/owned_generation_bits_too_large.zig",
        .message = "poolside generation_bits must be between 2 and 64",
    },
    .{
        .name = "ownership_bits_too_small",
        .path = "test/compile_errors/ownership_bits_too_small.zig",
        .message = "poolside ownership_bits must be between 2 and 64",
    },
    .{
        .name = "ownership_bits_too_large",
        .path = "test/compile_errors/ownership_bits_too_large.zig",
        .message = "poolside ownership_bits must be between 2 and 64",
    },
    .{
        .name = "ownership_epoch_signed",
        .path = "test/compile_errors/ownership_epoch_signed.zig",
        // `expect_errors.contains` matches a whole rendered line, so the
        // message includes the offending type name the same way the compiler
        // reports it.
        .message = "poolside ownership epoch must be an unsigned integer, found i32",
        .import = .ownership,
    },
    .{
        .name = "ownership_epoch_not_integer",
        .path = "test/compile_errors/ownership_epoch_not_integer.zig",
        .message = "poolside ownership epoch must be an unsigned integer, found f64",
        .import = .ownership,
    },
    .{
        .name = "ownership_epoch_too_small",
        .path = "test/compile_errors/ownership_epoch_too_small.zig",
        .message = "poolside ownership epoch must have between 2 and 64 bits",
        .import = .ownership,
    },
    .{
        .name = "ownership_epoch_too_large",
        .path = "test/compile_errors/ownership_epoch_too_large.zig",
        .message = "poolside ownership epoch must have between 2 and 64 bits",
        .import = .ownership,
    },
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const poolside = b.addModule("poolside", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    // `poolside` is generic, so an installed static archive would contain no
    // usable symbols. Compiling the tests once gives the default build
    // meaningful coverage without installing an empty artifact. `zig build
    // test` remains the full verification entry point.
    const installed_tests = b.addTest(.{ .root_module = poolside });
    b.getInstallStep().dependOn(&installed_tests.step);

    const test_step = b.step("test", "Run the poolside test suite in every supported build mode");

    for (test_modes) |mode| {
        const module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = mode,
        });
        const mode_tests = b.addTest(.{
            .name = b.fmt("poolside-test-{s}", .{@tagName(mode)}),
            .root_module = module,
        });
        test_step.dependOn(&b.addRunArtifact(mode_tests).step);
    }

    const ownership = b.createModule(.{
        .root_source_file = b.path("src/ownership.zig"),
        .target = target,
        .optimize = optimize,
    });

    for (compile_error_cases) |case| {
        const import: std.Build.Module.Import = switch (case.import) {
            .poolside => .{ .name = "poolside", .module = poolside },
            .ownership => .{ .name = "ownership", .module = ownership },
        };
        const module = b.createModule(.{
            .root_source_file = b.path(case.path),
            .target = target,
            .optimize = .debug,
            .imports = &.{import},
        });
        const fixture = b.addObject(.{ .name = case.name, .root_module = module });
        fixture.expect_errors = .{ .contains = case.message };
        test_step.dependOn(&fixture.step);
    }

    // Expected safety failures abort the process, so each one runs in a child
    // process and a verifier asserts the failure and any Poolside diagnostic.
    for (safety_modes) |mode| {
        const mode_name = @tagName(mode);
        const poolside_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = mode,
        });
        const helper_module = b.createModule(.{
            .root_source_file = b.path("test/safety_failures/violation.zig"),
            .target = target,
            .optimize = mode,
            .imports = &.{.{ .name = "poolside", .module = poolside_module }},
        });
        const helper = b.addExecutable(.{
            .name = b.fmt("poolside-safety-violation-{s}", .{mode_name}),
            .root_module = helper_module,
        });

        const verifier_module = b.createModule(.{
            .root_source_file = b.path("test/safety_failures/verify.zig"),
            .target = target,
            .optimize = .debug,
        });
        const verifier = b.addExecutable(.{
            .name = b.fmt("poolside-safety-verify-{s}", .{mode_name}),
            .root_module = verifier_module,
        });

        const run_verifier = b.addRunArtifact(verifier);
        run_verifier.addArtifactArg(helper);
        test_step.dependOn(&run_verifier.step);
    }

    const poolside_bench = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = .fast,
    });
    const bench_module = b.createModule(.{
        .root_source_file = b.path("bench/deref.zig"),
        .target = target,
        .optimize = .fast,
        .imports = &.{.{ .name = "poolside", .module = poolside_bench }},
    });
    const bench = b.addExecutable(.{
        .name = "poolside-bench",
        .root_module = bench_module,
    });
    const run_bench = b.addRunArtifact(bench);
    run_bench.addPassthruArgs();
    const bench_step = b.step("bench", "Run fast microbenchmarks");
    bench_step.dependOn(&run_bench.step);
}
