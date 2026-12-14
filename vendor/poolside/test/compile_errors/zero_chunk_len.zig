// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: a pool needs at least one slot per chunk.
const poolside = @import("poolside");

comptime {
    _ = poolside.PoolWithOptions(u32, .{ .chunk_len = 0 });
}
