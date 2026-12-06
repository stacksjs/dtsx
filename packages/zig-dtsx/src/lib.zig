/// C ABI exports for Bun FFI integration.
/// Provides process_source(+len variants), result_length, free_result.
const std = @import("std");
const platform = @import("platform.zig");

/// The standard panic handlers print through `std.Io`; see platform.zig for
/// why the Darwin library avoids it. This one prints the message and aborts.
pub const panic = if (platform.direct_libc) std.debug.FullPanic(reportPanic) else std.debug.FullPanic(std.debug.defaultPanic);

extern "c" fn write(fd: c_int, buffer: [*]const u8, count: usize) isize;
extern "c" fn abort() noreturn;

fn reportPanic(message: []const u8, first_trace_address: ?usize) noreturn {
    _ = first_trace_address;
    _ = write(2, "panic: ", 7);
    _ = write(2, message.ptr, message.len);
    _ = write(2, "\n", 1);
    abort();
}
const Scanner = @import("scanner.zig").Scanner;
const emitter = @import("emitter.zig");
const module_specifiers = @import("module_specifiers.zig");

const ProcessResult = struct {
    ptr: [*]const u8,
    len: usize,
};

fn emptyResult() ProcessResult {
    const empty = std.heap.c_allocator.alloc(u8, 1) catch @panic("OOM");
    empty[0] = 0;
    return .{ .ptr = empty.ptr, .len = 0 };
}

fn emissionStatus(err: anyerror) u32 {
    return switch (err) {
        error.InvalidContext => 1,
        error.UnsupportedContextVersion => 2,
        error.UnresolvedModuleSpecifier => 3,
        error.UnsupportedValueFlow => 5,
        else => 4,
    };
}

/// Error-aware source emission. Status zero includes a valid empty declaration
/// result. Every returned pointer follows the existing free_result contract.
export fn process_source_checked_v1(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    out_len: *u64,
    out_status: *u32,
) [*]const u8 {
    return process_source_checked_v2(input, len, keep_comments, isolated_declarations, -1, out_len, out_status);
}

/// Additive error-aware source emission that carries the source's JSX syntax mode
/// (`-1` = unspecified, `0` = TypeScript, `1` = TSX/JSX) without requiring a JSON
/// context or SHA-256 verification when no module rewrites or inference sources exist.
export fn process_source_checked_v2(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    jsx_syntax: i8,
    out_len: *u64,
    out_status: *u32,
) [*]const u8 {
    out_len.* = 0;
    out_status.* = 0;
    const jsx_mode: ?bool = if (jsx_syntax < 0) null else jsx_syntax != 0;
    const result = processSourceUsingArenaWithJsx(getOrInitArena(), input, len, keep_comments, isolated_declarations, null, jsx_mode) catch |err| {
        out_status.* = emissionStatus(err);
        return emptyResult().ptr;
    };
    out_len.* = @intCast(result.len);
    return result.ptr;
}

/// Allocator that backs the first output buffer allocation directly inside a
/// caller-provided scratch buffer (`out_buf[0..out_cap]`), eliminating both the
/// arena allocation and the final memcpy on the FFI hot path. If the output
/// grows past `out_cap`, it seamlessly falls back to `fallback`.
const OutputBufferAllocator = struct {
    scratch: []u8,
    fallback: std.mem.Allocator,
    used_scratch: bool = false,

    const vtable = std.mem.Allocator.VTable{
        .alloc = allocFn,
        .resize = resizeFn,
        .remap = remapFn,
        .free = freeFn,
    };

    fn allocator(self: *OutputBufferAllocator) std.mem.Allocator {
        return .{ .ptr = self, .vtable = &vtable };
    }

    fn allocFn(ctx: *anyopaque, len: usize, alignment: std.mem.Alignment, ret_addr: usize) ?[*]u8 {
        const self: *OutputBufferAllocator = @ptrCast(@alignCast(ctx));
        if (!self.used_scratch and len <= self.scratch.len and alignment.toByteUnits() <= 1) {
            self.used_scratch = true;
            return self.scratch.ptr;
        }
        return self.fallback.rawAlloc(len, alignment, ret_addr);
    }

    fn resizeFn(ctx: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, ret_addr: usize) bool {
        const self: *OutputBufferAllocator = @ptrCast(@alignCast(ctx));
        if (memory.ptr == self.scratch.ptr) {
            return new_len <= self.scratch.len;
        }
        return self.fallback.rawResize(memory, alignment, new_len, ret_addr);
    }

    fn remapFn(ctx: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, ret_addr: usize) ?[*]u8 {
        const self: *OutputBufferAllocator = @ptrCast(@alignCast(ctx));
        if (memory.ptr == self.scratch.ptr) {
            return if (new_len <= self.scratch.len) memory.ptr else null;
        }
        return self.fallback.rawRemap(memory, alignment, new_len, ret_addr);
    }

    fn freeFn(ctx: *anyopaque, memory: []u8, alignment: std.mem.Alignment, ret_addr: usize) void {
        const self: *OutputBufferAllocator = @ptrCast(@alignCast(ctx));
        if (memory.ptr == self.scratch.ptr) return;
        self.fallback.rawFree(memory, alignment, ret_addr);
    }
};

/// Zero-alloc-return error-aware emission into a caller-provided scratch buffer.
/// When the emitted output fits in `out_buf[0..out_cap]`, emits directly into
/// `out_buf`, writes `out_len` and `out_status = 0`, and returns `null` (caller
/// skips `free_result`). When output exceeds `out_cap`, allocates via c_allocator
/// and returns a non-null pointer that must be released with `free_result`.
/// On error, sets `out_status != 0`, `out_len = 0`, and returns `null`.
export fn process_source_into_v2(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    jsx_syntax: i8,
    out_buf: [*]u8,
    out_cap: usize,
    out_len: *u64,
    out_status: *u32,
) ?[*]const u8 {
    out_len.* = 0;
    out_status.* = 0;
    if (len == 0) return null;
    const jsx_mode: ?bool = if (jsx_syntax < 0) null else jsx_syntax != 0;
    const arena = getOrInitArena();
    _ = arena.reset(.retain_capacity);
    const arena_alloc = arena.allocator();
    const source = input[0..len];

    var scanner = Scanner.init(arena_alloc, source, keep_comments, isolated_declarations);
    if (jsx_mode) |jsx| scanner.jsx_syntax = jsx;
    _ = scanner.scan() catch |err| {
        out_status.* = emissionStatus(err);
        return null;
    };

    var out_buf_alloc = OutputBufferAllocator{
        .scratch = out_buf[0..out_cap],
        .fallback = arena_alloc,
    };
    const default_import_order = [_][]const u8{"bun"};
    const dts_output = emitter.processScannedDeclarations(
        arena_alloc,
        out_buf_alloc.allocator(),
        scanner.declarations.items,
        source,
        keep_comments,
        &default_import_order,
        null,
        .{ .external_module = scanner.external_module, .exact_owned_result = false },
    ) catch |err| {
        out_status.* = emissionStatus(err);
        return null;
    };

    out_len.* = @intCast(dts_output.len);
    if (dts_output.len <= out_cap) {
        if (dts_output.len > 0 and dts_output.ptr != out_buf) {
            @memcpy(out_buf[0..dts_output.len], dts_output);
        }
        return null;
    }

    const overflow = std.heap.c_allocator.alloc(u8, dts_output.len + 1) catch {
        out_len.* = 0;
        out_status.* = 4;
        return null;
    };
    @memcpy(overflow[0..dts_output.len], dts_output);
    overflow[dts_output.len] = 0;
    return overflow.ptr;
}

/// Process TypeScript source → .d.ts output.
/// Returns a pointer to the result string (null-terminated).
/// Caller must call free_result() when done.
export fn process_source(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
) [*]const u8 {
    const result = processSourceInternal(input, len, keep_comments, false) catch {
        // Return empty string on error — must be c_allocator-allocated so free_result() is safe
        return emptyResult().ptr;
    };
    return result.ptr;
}

/// Process source and return output length through out_len.
/// This avoids an extra pass in result_length() on the JS side.
export fn process_source_with_len(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    out_len: *u64,
) [*]const u8 {
    const result = processSourceInternal(input, len, keep_comments, false) catch {
        out_len.* = 0;
        return emptyResult().ptr;
    };
    out_len.* = @intCast(result.len);
    return result.ptr;
}

/// Thread-local arena: reuse across calls to avoid repeated mmap/munmap syscalls.
/// reset(.retain_capacity) keeps the backing memory warm in CPU cache.
threadlocal var tls_arena: ?std.heap.ArenaAllocator = null;

fn getOrInitArena() *std.heap.ArenaAllocator {
    if (tls_arena == null) {
        tls_arena = std.heap.ArenaAllocator.init(std.heap.c_allocator);
    }
    return &(tls_arena.?);
}

fn processSourceInternal(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
) !ProcessResult {
    return processSourceInternalWithContext(input, len, keep_comments, isolated_declarations, null);
}

fn processSourceInternalWithContext(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    context_json: ?[]const u8,
) !ProcessResult {
    if (len == 0 and context_json == null) return emptyResult();
    return processSourceUsingArena(getOrInitArena(), input, len, keep_comments, isolated_declarations, context_json);
}

fn processSourceUsingArena(
    arena: *std.heap.ArenaAllocator,
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    context_json: ?[]const u8,
) !ProcessResult {
    return processSourceUsingArenaWithJsx(arena, input, len, keep_comments, isolated_declarations, context_json, null);
}

fn processSourceUsingArenaWithJsx(
    arena: *std.heap.ArenaAllocator,
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    context_json: ?[]const u8,
    jsx_syntax: ?bool,
) !ProcessResult {
    if (len == 0 and context_json == null) return emptyResult();
    const source = input[0..len];

    // Reuse this caller's scratch pages between files. The caller owns the
    // arena lifetime; result allocations remain independent of these pages.
    _ = arena.reset(.retain_capacity);
    const arena_alloc = arena.allocator();
    var context: ?module_specifiers.Context = if (context_json) |json|
        try module_specifiers.parse(arena_alloc, json, source)
    else
        null;
    defer if (context) |*value| value.deinit();

    // Validate a supplied context even when its source is empty.
    if (len == 0) return emptyResult();

    // Scan
    var scanner = Scanner.init(arena_alloc, source, keep_comments, isolated_declarations);
    if (jsx_syntax) |jsx| scanner.jsx_syntax = jsx;
    if (context) |value| {
        scanner.inference_sources = value.wire.inferenceSources;
        scanner.setSourceFilename(value.wire.sourceFile);
    }
    _ = try scanner.scan();

    // Emit — result buffer uses c_allocator directly so it survives arena.reset().
    // processDeclarations appends '\0' before toOwnedSlice, so the result is
    // already null-terminated with no extra copy needed.
    const default_import_order = [_][]const u8{"bun"};
    const dts_output = try emitter.processScannedDeclarations(
        arena_alloc,
        std.heap.c_allocator,
        scanner.declarations.items,
        source,
        keep_comments,
        &default_import_order,
        if (context) |*value| value else null,
        .{ .external_module = scanner.external_module },
    );

    // dts_output[0..len] is content, dts_output.ptr[len] == 0 (null terminator)
    return .{ .ptr = dts_output.ptr, .len = dts_output.len };
}

/// Additive context ABI v1. All legacy signatures and allocation rules remain
/// unchanged. Status: 0 success, 1 invalid context, 2 unsupported version,
/// 3 unresolved module, 4 emission failure, 5 unsupported source value flow.
/// Failure still returns a freeable,
/// empty, NUL-terminated allocation and initializes both output fields.
export fn process_source_with_context_v1(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    context: [*]const u8,
    context_len: usize,
    out_len: *u64,
    out_status: *u32,
) [*]const u8 {
    out_len.* = 0;
    out_status.* = 0;
    const result = processSourceInternalWithContext(input, len, keep_comments, isolated_declarations, context[0..context_len]) catch |err| {
        out_status.* = emissionStatus(err);
        return emptyResult().ptr;
    };
    out_len.* = @intCast(result.len);
    return result.ptr;
}

/// Get the length of a result string (without null terminator).
/// Scan to the null terminator without reading beyond the caller-owned buffer.
export fn result_length(ptr: [*]const u8) usize {
    var i: usize = 0;
    while (ptr[i] != 0) : (i += 1) {}
    return i;
}

/// Free a result string previously returned by process_source
export fn free_result(ptr: [*]const u8, len: usize) void {
    const slice = @as([*]u8, @constCast(ptr))[0 .. len + 1]; // +1 for null terminator
    std.heap.c_allocator.free(slice);
}

/// Process source with isolatedDeclarations option
export fn process_source_with_options(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
) [*]const u8 {
    const result = processSourceInternal(input, len, keep_comments, isolated_declarations) catch {
        return emptyResult().ptr;
    };
    return result.ptr;
}

/// Same as process_source_with_options but returns length through out_len.
export fn process_source_with_options_len(
    input: [*]const u8,
    len: usize,
    keep_comments: bool,
    isolated_declarations: bool,
    out_len: *u64,
) [*]const u8 {
    const result = processSourceInternal(input, len, keep_comments, isolated_declarations) catch {
        out_len.* = 0;
        return emptyResult().ptr;
    };
    out_len.* = @intCast(result.len);
    return result.ptr;
}

// ---------------------------------------------------------------------------
// Batch API — process multiple files in parallel from a single FFI call
// ---------------------------------------------------------------------------

const BatchTask = struct {
    input: [*]const u8,
    input_len: usize,
    keep_comments: bool,
    isolated_declarations: bool = false,
    jsx_syntax: ?bool = null,
    out_ptr: *usize, // where to write result pointer
    out_len: *u64, // where to write result length
    out_status: ?*u32 = null,
};

fn batchWorker(tasks: []const BatchTask) void {
    batchWorkerWithBacking(tasks, std.heap.c_allocator);
}

fn batchWorkerWithBacking(tasks: []const BatchTask, backing: std.mem.Allocator) void {
    // These callbacks usually run on short-lived native threads. A TLS arena
    // would lose its malloc-backed pages when the thread exits. Keep scratch
    // local to the worker while returned results retain their C ABI ownership.
    var arena = std.heap.ArenaAllocator.init(backing);
    defer arena.deinit();
    batchWorkerUsingArena(tasks, &arena);
}

fn batchWorkerUsingArena(tasks: []const BatchTask, arena: *std.heap.ArenaAllocator) void {
    for (tasks) |task| {
        if (task.out_status) |status| status.* = 0;
        const result = processSourceUsingArenaWithJsx(arena, task.input, task.input_len, task.keep_comments, task.isolated_declarations, null, task.jsx_syntax) catch |err| {
            if (task.out_status) |status| status.* = emissionStatus(err);
            const empty = emptyResult();
            task.out_ptr.* = @intFromPtr(empty.ptr);
            task.out_len.* = 0;
            continue;
        };
        task.out_ptr.* = @intFromPtr(result.ptr);
        task.out_len.* = @intCast(result.len);
    }
}

test "a completed native batch worker releases scratch allocations while its results survive" {
    const sources = [_][]const u8{
        "export class Calculate { #hidden = () => ({ value: 2 }); value(): number { return this.#hidden().value } }",
        "let value: number | undefined = 7; if (Math.random() > 0.5) { value = undefined; } export const alias = value;",
        "",
        "export const healthy: number = 1;",
    };
    var pointers: [sources.len]usize = @splat(0);
    var lengths: [sources.len]u64 = @splat(0);
    var statuses: [sources.len]u32 = @splat(999);
    var tasks: [sources.len]BatchTask = undefined;
    for (sources, 0..) |source, index| tasks[index] = .{ .input = source.ptr, .input_len = source.len, .keep_comments = true, .out_ptr = &pointers[index], .out_len = &lengths[index], .out_status = &statuses[index] };
    const Probe = struct {
        tasks: []const BatchTask,
        live_bytes: usize = 0,
        clean: bool = false,

        fn run(self: *@This()) void {
            var allocator = std.heap.DebugAllocator(.{ .enable_memory_limit = true }){};
            batchWorkerWithBacking(self.tasks, allocator.allocator());
            self.live_bytes = allocator.total_requested_bytes;
            self.clean = allocator.deinit() == .ok;
        }
    };
    var probe = Probe{ .tasks = &tasks };
    const thread = try std.Thread.spawn(.{}, Probe.run, .{&probe});
    thread.join();
    defer free_batch_results(&pointers, &lengths, sources.len);
    try std.testing.expectEqualSlices(u32, &.{ 0, 5, 0, 0 }, &statuses);
    const private: [*]const u8 = @ptrFromInt(pointers[0]);
    try std.testing.expect(std.mem.indexOf(u8, private[0..@intCast(lengths[0])], "value(): number") != null);
    try std.testing.expect(std.mem.indexOf(u8, private[0..@intCast(lengths[0])], "#private") != null);
    const healthy: [*]const u8 = @ptrFromInt(pointers[3]);
    try std.testing.expectEqualStrings("export declare const healthy: number;", healthy[0..@intCast(lengths[3])]);
    try std.testing.expectEqual(@as(usize, 0), probe.live_bytes);
    try std.testing.expect(probe.clean);
}

/// Process multiple files in parallel.
/// inputs: array of pointers to source buffers
/// input_lens: array of source lengths
/// count: number of files
/// keep_comments: whether to preserve comments
/// out_ptrs: pre-allocated array where result pointers are written (as usize)
/// out_lens: pre-allocated array where result lengths are written
/// thread_count: number of worker threads (0 = auto-detect)
export fn process_batch(
    inputs: [*]const [*]const u8,
    input_lens: [*]const u64,
    count: u32,
    keep_comments: bool,
    out_ptrs: [*]usize,
    out_lens: [*]u64,
    thread_count: u32,
) void {
    processBatchInternal(inputs, input_lens, count, keep_comments, false, null, out_ptrs, out_lens, thread_count, null);
}

/// Checked batch emission retains native parallelism and reports each result's
/// status separately. A failure cannot masquerade as a valid empty result.
export fn process_batch_checked_v1(
    inputs: [*]const [*]const u8,
    input_lens: [*]const u64,
    count: u32,
    keep_comments: bool,
    out_ptrs: [*]usize,
    out_lens: [*]u64,
    thread_count: u32,
    out_statuses: [*]u32,
) void {
    processBatchInternal(inputs, input_lens, count, keep_comments, false, null, out_ptrs, out_lens, thread_count, out_statuses);
}

/// Checked batch emission with isolatedDeclarations and per-file JSX syntax mode
/// (`-1` = unspecified, `0` = TypeScript, `1` = TSX/JSX).
export fn process_batch_checked_v2(
    inputs: [*]const [*]const u8,
    input_lens: [*]const u64,
    count: u32,
    keep_comments: bool,
    isolated_declarations: bool,
    jsx_modes: ?[*]const i8,
    out_ptrs: [*]usize,
    out_lens: [*]u64,
    thread_count: u32,
    out_statuses: [*]u32,
) void {
    processBatchInternal(inputs, input_lens, count, keep_comments, isolated_declarations, jsx_modes, out_ptrs, out_lens, thread_count, out_statuses);
}

fn processBatchInternal(
    inputs: [*]const [*]const u8,
    input_lens: [*]const u64,
    count: u32,
    keep_comments: bool,
    isolated_declarations: bool,
    jsx_modes: ?[*]const i8,
    out_ptrs: [*]usize,
    out_lens: [*]u64,
    thread_count: u32,
    out_statuses: ?[*]u32,
) void {
    const n: usize = @intCast(count);
    if (n == 0) return;

    @memset(out_ptrs[0..n], 0);
    @memset(out_lens[0..n], 0);
    // Unstarted tasks remain explicit failures if task allocation fails.
    if (out_statuses) |statuses| @memset(statuses[0..n], 4);

    // Build task list
    const tasks = std.heap.c_allocator.alloc(BatchTask, n) catch return;
    defer std.heap.c_allocator.free(tasks);

    var total_bytes: usize = 0;
    for (0..n) |i| {
        const len_i: usize = @intCast(input_lens[i]);
        total_bytes += len_i;
        const jsx_syntax: ?bool = if (jsx_modes) |modes| (if (modes[i] < 0) null else modes[i] != 0) else null;
        tasks[i] = .{
            .input = inputs[i],
            .input_len = len_i,
            .keep_comments = keep_comments,
            .isolated_declarations = isolated_declarations,
            .jsx_syntax = jsx_syntax,
            .out_ptr = &out_ptrs[i],
            .out_len = &out_lens[i],
            .out_status = if (out_statuses) |statuses| &statuses[i] else null,
        };
    }

    // Determine thread count
    const max_threads: usize = if (thread_count > 0)
        @intCast(thread_count)
    else
        platform.cpuCount();
    // Cap thread count by both file count and total input bytes. Spawning pthreads
    // (16 MiB stack each + arena init) costs ~100 µs/thread and slows down small
    // batches (e.g. 101 tiny files = ~14 KB) compared to the warm thread-local arena.
    const min_files_per_thread = 4;
    const min_bytes_per_thread: usize = 48 * 1024;
    const desired_threads = @max(n / min_files_per_thread, 1);
    const byte_threads = @max(total_bytes / min_bytes_per_thread, 1);
    const num_threads = @min(@min(@min(max_threads, desired_threads), byte_threads), n);

    if (num_threads <= 1) {
        // Single-threaded: process all sequentially
        batchWorkerUsingArena(tasks, getOrInitArena());
        return;
    }

    // Distribute tasks across threads
    const chunks = std.heap.c_allocator.alloc([]const BatchTask, num_threads) catch {
        // Fallback to single-threaded
        batchWorkerUsingArena(tasks, getOrInitArena());
        return;
    };
    defer std.heap.c_allocator.free(chunks);
    const chunk_size = (n + num_threads - 1) / num_threads;
    var used: usize = 0;
    for (0..num_threads) |t| {
        const start = t * chunk_size;
        if (start >= n) break;
        chunks[used] = tasks[start..@min(start + chunk_size, n)];
        used += 1;
    }
    // A thread that cannot start runs its chunk on this one.
    platform.runOnThreads([]const BatchTask, batchWorker, std.heap.c_allocator, chunks[0..used]) catch batchWorkerUsingArena(tasks, getOrInitArena());
}

/// Free multiple results from a batch call.
export fn free_batch_results(ptrs: [*]const usize, lens: [*]const u64, count: u32) void {
    const n: usize = @intCast(count);
    for (0..n) |i| {
        if (ptrs[i] == 0) continue;
        const p: [*]u8 = @ptrFromInt(ptrs[i]);
        const l: usize = @intCast(lens[i]);
        std.heap.c_allocator.free(p[0 .. l + 1]); // +1 for null terminator
    }
}

test "result_length stays within the null-terminated allocation" {
    const value = [_]u8{ 'd', 't', 's', 'x', 0 };
    try std.testing.expectEqual(@as(usize, 4), result_length(&value));
    const empty = [_]u8{0};
    try std.testing.expectEqual(@as(usize, 0), result_length(&empty));
}

test "context ABI failure initializes status and returns a freeable empty result" {
    const source = "export const count = 1";
    const invalid_json = "{";
    var length: u64 = 999;
    var status: u32 = 999;
    const result = process_source_with_context_v1(source.ptr, source.len, true, false, invalid_json.ptr, invalid_json.len, &length, &status);
    defer free_result(result, @intCast(length));
    try std.testing.expectEqual(@as(u32, 1), status);
    try std.testing.expectEqual(@as(u64, 0), length);
    try std.testing.expectEqual(@as(u8, 0), result[0]);
}

test "checked source ABI distinguishes unsupported flow from valid empty output" {
    const unsupported = "let value: number | undefined = 7; if (Math.random() > 0.5) { value = undefined; } export const alias = value;";
    for ([_][]const u8{ unsupported, "", "export const healthy: number = 1;" }, 0..) |source, index| {
        var length: u64 = 999;
        var status: u32 = 999;
        const result = process_source_checked_v1(source.ptr, source.len, true, false, &length, &status);
        defer free_result(result, @intCast(length));
        try std.testing.expectEqual(@as(u32, if (index == 0) 5 else 0), status);
        if (index < 2) {
            try std.testing.expectEqual(@as(u64, 0), length);
            try std.testing.expectEqual(@as(u8, 0), result[0]);
        } else {
            try std.testing.expectEqualStrings("export declare const healthy: number;", result[0..@intCast(length)]);
        }
    }
}

test "checked parallel batch ABI initializes every status and retains successful siblings" {
    const cases = [_][]const u8{
        "export const healthy: number = 1;",
        "let value: number | undefined = 7; if (Math.random() > 0.5) { value = undefined; } export const alias = value;",
        "",
    };
    // At least four inputs per requested thread are needed to reach the
    // native parallel branch. Three inputs exercised only the caller path.
    const count = 16;
    var inputs: [count][*]const u8 = undefined;
    var lengths: [count]u64 = undefined;
    for (0..count) |index| {
        const source = cases[index % cases.len];
        inputs[index] = source.ptr;
        lengths[index] = source.len;
    }
    for ([_]u32{ 1, 2, 4 }) |threads| {
        var pointers: [count]usize = undefined;
        var output_lengths: [count]u64 = undefined;
        var statuses: [count]u32 = undefined;
        process_batch_checked_v1(&inputs, &lengths, count, true, &pointers, &output_lengths, threads, &statuses);
        defer free_batch_results(&pointers, &output_lengths, count);
        for (0..count) |index| {
            try std.testing.expectEqual(@as(u32, if (index % cases.len == 1) 5 else 0), statuses[index]);
            try std.testing.expect(pointers[index] != 0);
            if (index % cases.len == 0) {
                const healthy: [*]const u8 = @ptrFromInt(pointers[index]);
                try std.testing.expectEqualStrings("export declare const healthy: number;", healthy[0..@intCast(output_lengths[index])]);
            } else {
                try std.testing.expectEqual(@as(u64, 0), output_lengths[index]);
            }
        }
    }
}

test "legacy source and batch ABI exports keep their allocation and result contracts" {
    const source = "export const healthy: number = 1;";
    const expected = "export declare const healthy: number;";
    const plain = process_source(source.ptr, source.len, true);
    defer free_result(plain, @intCast(result_length(plain)));
    try std.testing.expectEqualStrings(expected, plain[0..@intCast(result_length(plain))]);
    var length: u64 = 999;
    const counted = process_source_with_len(source.ptr, source.len, true, &length);
    defer free_result(counted, @intCast(length));
    try std.testing.expectEqualStrings(expected, counted[0..@intCast(length)]);
    const options = process_source_with_options(source.ptr, source.len, true, false);
    defer free_result(options, @intCast(result_length(options)));
    try std.testing.expectEqualStrings(expected, options[0..@intCast(result_length(options))]);
    var options_length: u64 = 999;
    const counted_options = process_source_with_options_len(source.ptr, source.len, true, false, &options_length);
    defer free_result(counted_options, @intCast(options_length));
    try std.testing.expectEqualStrings(expected, counted_options[0..@intCast(options_length)]);
    const inputs = [_][*]const u8{source.ptr};
    const lengths = [_]u64{source.len};
    var pointers: [1]usize = undefined;
    var output_lengths: [1]u64 = undefined;
    process_batch(&inputs, &lengths, 1, true, &pointers, &output_lengths, 1);
    defer free_batch_results(&pointers, &output_lengths, 1);
    const batched: [*]const u8 = @ptrFromInt(pointers[0]);
    try std.testing.expectEqualStrings(expected, batched[0..@intCast(output_lengths[0])]);
}

test "processSourceInternal preserves nested JSX declarations end to end" {
    const source =
        \\export const Results = () => (
        \\  <List title="score > threshold" render={item => item.score > 0 ? <strong>{item.label}</strong> : <em>none</em>} />
        \\)
        \\export const resultCount = 2
    ;
    const result = try processSourceInternal(source.ptr, source.len, true, false);
    defer std.heap.c_allocator.free(@constCast(result.ptr)[0 .. result.len + 1]);
    const output = result.ptr[0..result.len];
    try std.testing.expect(std.mem.indexOf(u8, output, "Results: () => JSX.Element;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "resultCount: 2;") != null);
}

test "processSourceInternal reads an identifier named as after an operator as an operand" {
    const source =
        \\export const as = ($props as any).as || 'ul'
        \\export const statusTag = as === 'ul' || as === 'ol' ? 'li' : 'div'
        \\export const b = as === 'ol' ? 'li' : 'div'
        \\export const c = x > 1 ? 'a' : 'b'
        \\export const afterOr = x || as === 'ol' ? 'li' : 'div'
        \\export const afterAnd = x && as === 'ol' ? 1 : 2
    ;
    const expected =
        \\export declare const as: unknown;
        \\export declare const statusTag: 'li' | 'div';
        \\export declare const b: 'li' | 'div';
        \\export declare const c: 'a' | 'b';
        \\export declare const afterOr: 'li' | 'div';
        \\export declare const afterAnd: 1 | 2;
    ;
    const result = try processSourceInternal(source.ptr, source.len, true, false);
    defer std.heap.c_allocator.free(@constCast(result.ptr)[0 .. result.len + 1]);
    try std.testing.expectEqualStrings(expected, std.mem.trim(u8, result.ptr[0..result.len], " \t\r\n"));
}

test "processSourceInternal ends a statement at a line ending in an identifier named as" {
    const source =
        \\export const e = x && as
        \\export const f = 1
        \\export const afterOr = x || as
        \\export const alone = as
        \\export const member = $props.as
        \\export const nonNull = x && as!
        \\export const commented = x && as // the `as` prop
        \\export const afterSatisfies = x || satisfies
        \\export const afterOf = x ?? of
        \\export const asserted = value as
        \\  Record<string, number>
        \\export const satisfied = value satisfies
        \\  Config
        \\export const last = 2
    ;
    const expected =
        \\export declare const e: unknown;
        \\export declare const f: 1;
        \\export declare const afterOr: unknown;
        \\export declare const alone: unknown;
        \\export declare const member: unknown;
        \\export declare const nonNull: unknown;
        \\export declare const commented: unknown;
        \\export declare const afterSatisfies: unknown;
        \\export declare const afterOf: unknown;
        \\export declare const asserted: Record<string, number>;
        \\export declare const satisfied: Config;
        \\export declare const last: 2;
    ;
    const result = try processSourceInternal(source.ptr, source.len, true, false);
    defer std.heap.c_allocator.free(@constCast(result.ptr)[0 .. result.len + 1]);
    try std.testing.expectEqualStrings(expected, std.mem.trim(u8, result.ptr[0..result.len], " \t\r\n"));
}

test "processSourceInternal infers parenthesized one-line JSX arrow bodies" {
    const source = "export const Collection = <T,>({ items }: CollectionProps<T>) => (<ul>{items.map(item => <li>{String(item)}</li>)}</ul>)";
    const result = try processSourceInternal(source.ptr, source.len, true, false);
    defer std.heap.c_allocator.free(@constCast(result.ptr)[0 .. result.len + 1]);
    try std.testing.expect(std.mem.indexOf(u8, result.ptr[0..result.len], "Collection: <T,>({ items }: CollectionProps<T>) => JSX.Element;") != null);
}

test "process_source_into_v2 writes directly into caller buffer and overflows safely" {
    const source = "export const answer = 42;\n";
    var buf: [256]u8 = undefined;
    var out_len: u64 = 0;
    var out_status: u32 = 99;
    const ptr_inline = process_source_into_v2(source.ptr, source.len, true, false, 0, &buf, buf.len, &out_len, &out_status);
    try std.testing.expectEqual(@as(u32, 0), out_status);
    try std.testing.expect(ptr_inline == null);
    try std.testing.expect(std.mem.indexOf(u8, buf[0..@intCast(out_len)], "export declare const answer: 42;") != null);

    var tiny: [4]u8 = undefined;
    const ptr_overflow = process_source_into_v2(source.ptr, source.len, true, false, 0, &tiny, tiny.len, &out_len, &out_status);
    try std.testing.expectEqual(@as(u32, 0), out_status);
    try std.testing.expect(ptr_overflow != null);
    defer free_result(ptr_overflow.?, out_len);
    try std.testing.expect(std.mem.indexOf(u8, ptr_overflow.?[0..@intCast(out_len)], "export declare const answer: 42;") != null);
}

test "process_batch_checked_v2 respects per-file JSX mode and isolatedDeclarations across threads" {
    const ts_cast = "export const value = <number>1;";
    const tsx_elem = "export const View = () => <div />;";
    const count = 8;
    var inputs: [count][*]const u8 = undefined;
    var lengths: [count]u64 = undefined;
    var jsx_modes: [count]i8 = undefined;
    for (0..count) |i| {
        if (i % 2 == 0) {
            inputs[i] = ts_cast.ptr;
            lengths[i] = ts_cast.len;
            jsx_modes[i] = 0;
        } else {
            inputs[i] = tsx_elem.ptr;
            lengths[i] = tsx_elem.len;
            jsx_modes[i] = 1;
        }
    }
    var pointers: [count]usize = undefined;
    var out_lens: [count]u64 = undefined;
    var statuses: [count]u32 = undefined;
    process_batch_checked_v2(&inputs, &lengths, count, true, false, &jsx_modes, &pointers, &out_lens, 2, &statuses);
    defer free_batch_results(&pointers, &out_lens, count);
    for (0..count) |i| {
        try std.testing.expectEqual(@as(u32, 0), statuses[i]);
        const out_ptr: [*]const u8 = @ptrFromInt(pointers[i]);
        const out = out_ptr[0..@intCast(out_lens[i])];
        if (i % 2 == 0) {
            try std.testing.expect(std.mem.indexOf(u8, out, "export declare const value: number;") != null);
        } else {
            try std.testing.expect(std.mem.indexOf(u8, out, "JSX.Element") != null);
        }
    }
}
