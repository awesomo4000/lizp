// SPDX-License-Identifier: MPL-2.0

//! Performs exactly one expected safety failure, selected by the first
//! argument, and prints a case marker immediately before it. The process is
//! expected to fail the check, so reaching the end of `main` means the check
//! did not fire and this helper exits successfully to report that.
const std = @import("std");
const poolside = @import("poolside");

// Provenance is enabled explicitly so the stale-handle diagnostic is available
// in every mode this helper is built in, not only Debug.
const Pool = poolside.PoolWithOptions(u32, .{ .track_provenance = true });
const Owned = poolside.OwnedPoolWithOptions(u32, .{ .track_provenance = true });

pub fn main(init: std.process.Init) !void {
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 2) return error.MissingCaseName;
    const case = args[1];

    // Deliberately not a leak-checking allocator: every case is expected to
    // abort, and a leak report would change the exit status the verifier reads.
    var pool = Pool.init(std.heap.page_allocator);
    const handle = try pool.create(1);

    if (std.mem.eql(u8, case, "take")) {
        pool.lockPointers();
        announce(case);
        _ = pool.take(handle);
    } else if (std.mem.eql(u8, case, "discard")) {
        pool.lockPointers();
        announce(case);
        _ = pool.discard(handle);
    } else if (std.mem.eql(u8, case, "clear")) {
        pool.lockPointers();
        announce(case);
        pool.clearRetainingCapacity();
    } else if (std.mem.eql(u8, case, "deinit")) {
        pool.lockPointers();
        announce(case);
        pool.deinit();
    } else if (std.mem.eql(u8, case, "double_lock")) {
        pool.lockPointers();
        announce(case);
        pool.lockPointers();
    } else if (std.mem.eql(u8, case, "unbalanced_unlock")) {
        announce(case);
        pool.unlockPointers();
    } else if (std.mem.eql(u8, case, "stale_expect")) {
        _ = pool.takeAt(handle, @src());
        announce(case);
        _ = pool.expect(handle);
    } else if (std.mem.eql(u8, case, "stale_expect_const")) {
        _ = pool.discardAt(handle, @src());
        announce(case);
        _ = pool.expectConst(handle);
    } else if (std.mem.startsWith(u8, case, "owned_")) {
        try ownedCase(case["owned_".len..]);
    } else {
        return error.UnknownCase;
    }

    // The offending call returned, so the check is not enforcing anything.
    return;
}

/// Owned-pool cases. Each one performs a single violating call after its
/// marker, exactly like the plain-pool cases above.
fn ownedCase(case: []const u8) !void {
    var pool = Owned.init(std.heap.page_allocator);
    // Created with a source location so the stale-ownership diagnostic can
    // report where the current epoch was issued.
    const token = try pool.createAt(1, @src());

    if (std.mem.eql(u8, case, "take")) {
        pool.lockPointers();
        announce("owned_take");
        _ = pool.take(token);
    } else if (std.mem.eql(u8, case, "discard")) {
        pool.lockPointers();
        announce("owned_discard");
        _ = pool.discard(token);
    } else if (std.mem.eql(u8, case, "clear")) {
        pool.lockPointers();
        announce("owned_clear");
        pool.clearRetainingCapacity();
    } else if (std.mem.eql(u8, case, "deinit")) {
        pool.lockPointers();
        announce("owned_deinit");
        pool.deinit();
    } else if (std.mem.eql(u8, case, "transfer")) {
        var source = token;
        pool.lockPointers();
        announce("owned_transfer");
        _ = pool.transfer(&source) catch {};
    } else if (std.mem.eql(u8, case, "double_lock")) {
        pool.lockPointers();
        announce("owned_double_lock");
        pool.lockPointers();
    } else if (std.mem.eql(u8, case, "unbalanced_unlock")) {
        announce("owned_unbalanced_unlock");
        pool.unlockPointers();
    } else if (std.mem.eql(u8, case, "stale_object")) {
        _ = pool.takeAt(token, @src());
        announce("owned_stale_object");
        _ = pool.expect(token);
    } else if (std.mem.eql(u8, case, "stale_ownership")) {
        // The object stays live, so only the epoch check can reject this.
        const wrong_epoch = Owned.OwnedHandle.init(token.object(), token.ownership_epoch + 1);
        announce("owned_stale_ownership");
        _ = pool.expectConst(wrong_epoch);
    } else {
        return error.UnknownCase;
    }
}

fn announce(case: []const u8) void {
    std.debug.print("poolside-safety-case:{s}\n", .{case});
}
