<!-- SPDX-License-Identifier: MPL-2.0 -->

# Changelog

## 0.3.0 - 12/14/2026

- Raised the minimum Zig version to 0.17.1 and pinned it in `mise.toml`.
  The `zig-0.16.0` tag preserves the previous toolchain support.
- Added mise tasks for building, testing, and benchmarking Poolside.

## 0.2.0 - 08/27/2026

Adds dynamically checked unique ownership, and makes breaking changes to the
existing pool that this release ships together with it.

### Added

- `OwnedPool(T)`, `OwnedPoolWithOptions`, `TaggedOwnedPool`, and
  `TaggedOwnedPoolWithOptions`: generational storage where a live object has
  exactly one current ownership epoch, and only a token carrying that epoch may
  access, transfer, take, or discard it.
- `transfer` and `transferAt`, which rotate authority without moving the
  payload, changing the object identity, or touching any pool count. They clear
  the caller's source token and return the replacement. A failed transfer
  reports `error.StaleObject`, `error.StaleOwnership`, or
  `error.OwnershipExhausted` and changes nothing.
- `OwnedHandle` and `OwnershipState`, the standalone ownership token and
  authority state, usable without an allocator or a pool.
- `ObjectHandle`, a non-owning identity that answers `contains` and
  `provenance` but grants no payload access.
- Owned-pool provenance reporting the current ownership epoch and the site that
  issued it, and stale-access diagnostics that distinguish an ended object
  lifetime from revoked authority.

### Changed

- Replaced `destroy` and `destroyAt` with `take`, `takeAt`, `discard`, and
  `discardAt`. `take` transfers the stored payload to the caller; `discard`
  ends a lifetime without reading the slot.
- Removed automatic payload cleanup. Poolside no longer inspects `T` for a
  declaration named `deinit` and calls no method on `T` during take, discard,
  clear, pool deinit, or failed creation. Callers clean resource-owning
  payloads explicitly.
- Removed reachability analysis: `Pool.findUnreachable`, the `visitHandles`
  export, and the reflection module.
- Renamed `ProvenanceInfo.killed_at` to `ended_at` and changed stale-handle
  diagnostics to end-of-lifetime wording, since a lifetime can now end through
  take, discard, or clear.
- Added opt-in `lockPointers` and `unlockPointers`, backed by
  `std.debug.SafetyLock`, which reject pointer-invalidating operations in
  Debug and ReleaseSafe and add no state in ReleaseFast or ReleaseSmall.
- Documented the chunk and free-list allocation contract. Reusing a slot,
  access, transfer, take, discard, iteration, and clearing are allocation-free;
  `create` allocates only for capacity growth, and pool deinit releases all
  chunk storage.
- `OwnedPool.take` copies only `T` before ending the inner lifetime, avoiding a
  second payload copy through the stored ownership metadata.
- Documented the iterator mutation contract separately from pointer lifetime,
  and documented that tags separate pool types, not values of the same type.
- `zig build test` now runs every supported build mode and owns the
  compile-failure fixtures and the expected safety failures, including
  pointer-lock violations and the stale-handle diagnostic.
- Added `img` and `test` to the package paths and added take and discard
  benchmarks for small and large payloads, now including owned-pool get,
  transfer, take, and discard against the equivalent `Pool` operations.

## 0.1.0 - 08/11/2026

- Added the initial Zig 0.16 generational pool implementation.
- Added generation exhaustion retirement, stable chunked storage, payload
  cleanup, reachability analysis, correctness tests, and benchmarks.
- Added packed-struct and error-union traversal, validated payload cleanup
  signatures, clear provenance, and explicit configuration regression tests.
