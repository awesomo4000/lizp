// SPDX-License-Identifier: MPL-2.0

//! Expected to fail: the epoch must be an integer, not an arbitrary type.
const ownership = @import("ownership");

comptime {
    _ = ownership.OwnershipState(f64);
}
