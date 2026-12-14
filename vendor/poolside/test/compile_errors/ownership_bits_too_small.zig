// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: one epoch bit cannot hold a cleared marker and a claim.
const poolside = @import("poolside");

comptime {
    _ = poolside.OwnedPoolWithOptions(u32, .{ .ownership_bits = 1 });
}
