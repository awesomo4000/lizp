// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: one generation bit cannot encode a live and a dead state.
const poolside = @import("poolside");

comptime {
    _ = poolside.OwnedPoolWithOptions(u32, .{ .generation_bits = 1 });
}
