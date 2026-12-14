// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: one epoch bit cannot hold a cleared marker and a claim.
const ownership = @import("ownership");

comptime {
    _ = ownership.OwnedHandle(u32, u1, struct {});
}
