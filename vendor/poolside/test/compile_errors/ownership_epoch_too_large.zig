// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: the epoch counter is capped at 64 bits.
const ownership = @import("ownership");

comptime {
    _ = ownership.OwnedHandle(u32, u65, struct {});
}
