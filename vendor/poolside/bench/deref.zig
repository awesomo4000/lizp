// SPDX-License-Identifier: MPL-2.0

const std = @import("std");
const poolside = @import("poolside");

const Node = struct { a: u64, b: u64 };
const P = poolside.PoolWithOptions(Node, .{ .track_provenance = false });

fn now(io: std.Io) i96 {
    return std.Io.Clock.awake.now(io).nanoseconds;
}

fn nsPerOp(elapsed: i96, operations: usize) f64 {
    return @as(f64, @floatFromInt(elapsed)) / @as(f64, @floatFromInt(operations));
}

/// Payloads for the lifetime benchmarks. `take` returns `T` by value, so its
/// cost tracks payload size while `discard` never reads the slot.
const Small = struct { header: u64, tail: u64 };
const Large = struct { header: u64, body: [63]u64 };

const LifetimeResult = struct { get: f64, take: f64, discard: f64 };
const OwnedResult = struct { get: f64, transfer: f64, take: f64, discard: f64 };

fn lifetimeBest(
    comptime Payload: type,
    io: std.Io,
    allocator: std.mem.Allocator,
    count: usize,
    repetitions: usize,
    sink: *u64,
) !LifetimeResult {
    const Pool = poolside.PoolWithOptions(Payload, .{ .track_provenance = false });
    var pool = Pool.init(allocator);
    defer pool.deinit();

    const handles = try allocator.alloc(Pool.Handle, count);
    defer allocator.free(handles);

    var result = LifetimeResult{
        .get = std.math.inf(f64),
        .take = std.math.inf(f64),
        .discard = std.math.inf(f64),
    };
    for (0..repetitions) |_| {
        for (handles, 0..) |*handle, i| handle.* = try pool.create(makeValue(Payload, i));
        var start = now(io);
        for (handles) |handle| sink.* +%= pool.expect(handle).header;
        result.get = @min(result.get, nsPerOp(now(io) - start, count));

        start = now(io);
        for (handles) |handle| {
            // Observing the whole value keeps the payload copy in the timing.
            var taken = pool.take(handle).?;
            std.mem.doNotOptimizeAway(&taken);
            sink.* +%= taken.header;
        }
        result.take = @min(result.take, nsPerOp(now(io) - start, count));

        for (handles, 0..) |*handle, i| handle.* = try pool.create(makeValue(Payload, i));
        start = now(io);
        for (handles) |handle| sink.* +%= @intFromBool(pool.discard(handle));
        result.discard = @min(result.discard, nsPerOp(now(io) - start, count));
    }
    return result;
}

/// The same measurements through `OwnedPool`, which adds one epoch load and
/// comparison to access and a checked epoch increment to transfer.
fn ownedBest(
    comptime Payload: type,
    io: std.Io,
    allocator: std.mem.Allocator,
    count: usize,
    repetitions: usize,
    sink: *u64,
) !OwnedResult {
    const Owned = poolside.OwnedPoolWithOptions(Payload, .{ .track_provenance = false });
    var pool = Owned.init(allocator);
    defer pool.deinit();

    const tokens = try allocator.alloc(Owned.OwnedHandle, count);
    defer allocator.free(tokens);

    var result = OwnedResult{
        .get = std.math.inf(f64),
        .transfer = std.math.inf(f64),
        .take = std.math.inf(f64),
        .discard = std.math.inf(f64),
    };
    for (0..repetitions) |_| {
        for (tokens, 0..) |*token, i| token.* = try pool.create(makeValue(Payload, i));
        var start = now(io);
        for (tokens) |token| sink.* +%= pool.expect(token).header;
        result.get = @min(result.get, nsPerOp(now(io) - start, count));

        start = now(io);
        for (tokens) |*token| token.* = try pool.transfer(token);
        result.transfer = @min(result.transfer, nsPerOp(now(io) - start, count));

        start = now(io);
        for (tokens) |token| {
            var taken = pool.take(token).?;
            std.mem.doNotOptimizeAway(&taken);
            sink.* +%= taken.header;
        }
        result.take = @min(result.take, nsPerOp(now(io) - start, count));

        for (tokens, 0..) |*token, i| token.* = try pool.create(makeValue(Payload, i));
        start = now(io);
        for (tokens) |token| sink.* +%= @intFromBool(pool.discard(token));
        result.discard = @min(result.discard, nsPerOp(now(io) - start, count));
    }
    return result;
}

/// Fully initializes the payload so the take benchmark copies real bytes
/// rather than undefined ones.
fn makeValue(comptime Payload: type, index: usize) Payload {
    var value: Payload = undefined;
    value.header = index;
    if (@hasField(Payload, "tail")) value.tail = index *% 3;
    if (@hasField(Payload, "body")) {
        for (&value.body, 0..) |*element, i| element.* = index *% (i + 1);
    }
    return value;
}

fn printPair(
    stdout: *std.Io.Writer,
    comptime label: []const u8,
    plain: f64,
    owned: f64,
) !void {
    try stdout.print(
        "  {s: <8} pool {d:>6.2} ns/op   owned {d:>6.2} ns/op ({d:.2}x)\n",
        .{ label, plain, owned, owned / plain },
    );
}

pub fn main(init: std.process.Init) !void {
    const allocator = std.heap.page_allocator;
    const io = init.io;
    const count: usize = 200_000;
    const repetitions = 7;

    const pointers = try allocator.alloc(*Node, count);
    defer allocator.free(pointers);
    var initialized_pointers: usize = 0;
    defer for (pointers[0..initialized_pointers]) |pointer| allocator.destroy(pointer);
    for (pointers, 0..) |*pointer, i| {
        pointer.* = try allocator.create(Node);
        pointer.*.* = .{ .a = i, .b = i * 3 };
        initialized_pointers += 1;
    }

    const dense = try allocator.alloc(Node, count);
    defer allocator.free(dense);
    for (dense, 0..) |*node, i| node.* = .{ .a = i, .b = i * 3 };

    var pool = P.init(allocator);
    defer pool.deinit();
    const handles = try allocator.alloc(P.Handle, count);
    defer allocator.free(handles);
    for (handles, 0..) |*handle, i| {
        handle.* = try pool.create(.{ .a = i, .b = i * 3 });
    }

    const order = try allocator.alloc(u32, count);
    defer allocator.free(order);
    for (order, 0..) |*index, i| index.* = @intCast(i);
    var prng = std.Random.DefaultPrng.init(0x504f4f4c);
    prng.random().shuffle(u32, order);

    var pointer_best = std.math.inf(f64);
    var dense_best = std.math.inf(f64);
    var handle_best = std.math.inf(f64);
    var iteration_best = std.math.inf(f64);
    var sink: u64 = 0;
    for (0..repetitions) |_| {
        var start = now(io);
        for (order) |index| sink +%= pointers[index].a;
        pointer_best = @min(pointer_best, nsPerOp(now(io) - start, count));

        start = now(io);
        for (order) |index| sink +%= dense[index].a;
        dense_best = @min(dense_best, nsPerOp(now(io) - start, count));

        start = now(io);
        for (order) |index| sink +%= pool.expect(handles[index]).a;
        handle_best = @min(handle_best, nsPerOp(now(io) - start, count));

        start = now(io);
        var iterator_ = pool.iterator();
        while (iterator_.next()) |entry| sink +%= entry.value.a;
        iteration_best = @min(iteration_best, nsPerOp(now(io) - start, count));
    }
    std.mem.doNotOptimizeAway(sink);

    const small = try lifetimeBest(Small, io, allocator, count, repetitions, &sink);
    const large = try lifetimeBest(Large, io, allocator, count, repetitions, &sink);
    const owned_small = try ownedBest(Small, io, allocator, count, repetitions, &sink);
    const owned_large = try ownedBest(Large, io, allocator, count, repetitions, &sink);
    std.mem.doNotOptimizeAway(sink);

    var buffer: [1024]u8 = undefined;
    var writer = std.Io.File.stdout().writer(io, &buffer);
    const stdout = &writer.interface;
    try stdout.print("poolside fast microbenchmark ({d} objects)\n", .{count});
    try stdout.print("  random allocated *T    {d:.2} ns/op\n", .{pointer_best});
    try stdout.print("  random dense index     {d:.2} ns/op\n", .{dense_best});
    try stdout.print("  random checked handle  {d:.2} ns/op ({d:.2}x dense)\n", .{ handle_best, handle_best / dense_best });
    try stdout.print("  dense pool iteration   {d:.2} ns/op\n", .{iteration_best});
    try stdout.print("\npool lifetime, small payload ({d} B)\n", .{@sizeOf(Small)});
    try printPair(stdout, "get", small.get, owned_small.get);
    try printPair(stdout, "take", small.take, owned_small.take);
    try printPair(stdout, "discard", small.discard, owned_small.discard);
    try stdout.print("  owned transfer         {d:.2} ns/op\n", .{owned_small.transfer});

    try stdout.print("\npool lifetime, large payload ({d} B)\n", .{@sizeOf(Large)});
    try printPair(stdout, "get", large.get, owned_large.get);
    try printPair(stdout, "take", large.take, owned_large.take);
    try printPair(stdout, "discard", large.discard, owned_large.discard);
    try stdout.print("  owned transfer         {d:.2} ns/op\n", .{owned_large.transfer});
    try stdout.flush();
}
