// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: a signed epoch cannot represent the cleared marker rule.
const ownership = @import("ownership");

comptime {
    _ = ownership.OwnershipState(i32);
}
