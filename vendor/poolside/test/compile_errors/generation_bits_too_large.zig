// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: the generation counter is capped at 64 bits.
const poolside = @import("poolside");

comptime {
    _ = poolside.PoolWithOptions(u32, .{ .generation_bits = 65 });
}
