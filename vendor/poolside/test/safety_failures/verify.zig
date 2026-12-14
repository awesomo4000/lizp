// SPDX-License-Identifier: MPL-2.0

//! Runs every expected safety failure in a child process and requires each one
//! to fail. A case passes when the child does not exit successfully and its
//! standard error carries that case's marker, which is printed immediately
//! before the offending call.
//!
//! Any termination other than `exited(0)` counts, so POSIX signals and Windows
//! exception exit codes both work without matching Zig's panic wording. A case
//! may additionally require text from one of Poolside's own diagnostics.
const std = @import("std");

const Case = struct {
    name: []const u8,
    /// Poolside's own message for this case, when it has one. Zig's panic
    /// wording is never matched.
    diagnostic: ?[]const u8 = null,
};

const cases = [_]Case{
    .{ .name = "take" },
    .{ .name = "discard" },
    .{ .name = "clear" },
    .{ .name = "deinit" },
    .{ .name = "double_lock" },
    .{ .name = "unbalanced_unlock" },
    .{ .name = "stale_expect", .diagnostic = "object lifetime ended at" },
    .{ .name = "stale_expect_const", .diagnostic = "object lifetime ended at" },
    .{ .name = "owned_take" },
    .{ .name = "owned_discard" },
    .{ .name = "owned_clear" },
    .{ .name = "owned_deinit" },
    .{ .name = "owned_transfer" },
    .{ .name = "owned_double_lock" },
    .{ .name = "owned_unbalanced_unlock" },
    .{
        .name = "owned_stale_object",
        .diagnostic = "object lifetime ended at",
    },
    .{
        .name = "owned_stale_ownership",
        .diagnostic = "current epoch 1 was issued at",
    },
};

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const gpa = init.gpa;
    const io = init.io;

    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 2) return error.MissingHelperPath;
    const helper = args[1];

    var failures: usize = 0;
    for (cases) |case| {
        const result = try std.process.run(gpa, io, .{ .argv = &.{ helper, case.name } });
        defer gpa.free(result.stdout);
        defer gpa.free(result.stderr);

        const exited_successfully = switch (result.term) {
            .exited => |code| code == 0,
            else => false,
        };

        var marker_buffer: [64]u8 = undefined;
        const marker = try std.fmt.bufPrint(
            &marker_buffer,
            "poolside-safety-case:{s}",
            .{case.name},
        );
        const reached_call = std.mem.indexOf(u8, result.stderr, marker) != null;
        const saw_diagnostic = if (case.diagnostic) |text|
            std.mem.indexOf(u8, result.stderr, text) != null
        else
            true;

        if (exited_successfully or !reached_call or !saw_diagnostic) {
            failures += 1;
            std.debug.print(
                "safety case '{s}' was not rejected: termination={s}, reached call={}, diagnostic={}\n",
                .{ case.name, @tagName(result.term), reached_call, saw_diagnostic },
            );
        }
    }

    if (failures != 0) return error.SafetyCheckNotEnforced;
}
