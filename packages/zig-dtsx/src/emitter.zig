/// Emitter module — converts declarations to final .d.ts output.
/// Port of processor/index.ts.
const std = @import("std");
const ch = @import("char_utils.zig");
const types = @import("types.zig");
const type_inf = @import("type_inference.zig");
const Declaration = types.Declaration;
const DeclarationKind = types.DeclarationKind;
const module_specifiers = @import("module_specifiers.zig");
const references = @import("declaration_references.zig");
const comment_utils = @import("comments.zig");

/// Check if a character is an identifier character (for word boundary checks)
inline fn isIdentChar(c: u8) bool {
    return (c >= 'A' and c <= 'Z') or (c >= 'a' and c <= 'z') or (c >= '0' and c <= '9') or c == '_' or c == '$' or c > 127;
}

/// Check if `name` appears as a whole word in `text` — delegated to scanner.zig (single source of truth)
pub const isWordInText = @import("scanner.zig").isWordInText;

const ImportWordFilter = struct {
    first_bytes: [4]u64 = .{ 0, 0, 0, 0 },
    last_bytes: [4]u64 = .{ 0, 0, 0, 0 },
    len_mask: u64 = 0,
    min_len: usize = std.math.maxInt(usize),
    max_len: usize = 0,

    fn add(self: *ImportWordFilter, name: []const u8) void {
        if (name.len == 0) return;
        const b = name[0];
        const last = name[name.len - 1];
        self.first_bytes[b >> 6] |= @as(u64, 1) << @intCast(b & 63);
        self.last_bytes[last >> 6] |= @as(u64, 1) << @intCast(last & 63);
        self.len_mask |= @as(u64, 1) << @intCast(@min(name.len, 63));
        if (name.len < self.min_len) self.min_len = name.len;
        if (name.len > self.max_len) self.max_len = name.len;
    }

    inline fn matches(self: ImportWordFilter, first: u8, last: u8, len: usize) bool {
        if (len < self.min_len or len > self.max_len) return false;
        if ((self.len_mask & (@as(u64, 1) << @intCast(@min(len, 63)))) == 0) return false;
        if ((self.first_bytes[first >> 6] & (@as(u64, 1) << @intCast(first & 63))) == 0) return false;
        return (self.last_bytes[last >> 6] & (@as(u64, 1) << @intCast(last & 63))) != 0;
    }
};

/// Scan declaration code for imported identifiers, skipping comments, quoted
/// string literals, and non-interpolation template literal text.
fn collectUsedImportWords(
    candidates: *const std.StringHashMap(void),
    filter: ImportWordFilter,
    used: *std.StringHashMap(void),
    text: []const u8,
) void {
    const total = candidates.count();
    if (total == 0 or text.len < filter.min_len or used.count() >= total) return;
    var i: usize = 0;
    var in_template = false;
    var brace_depth: i32 = 0;
    var template_depths: [16]i32 = undefined;
    var template_top: usize = 0;
    while (i < text.len) {
        const c = text[i];
        if (in_template) {
            if (c == '\\') {
                i += 2;
                continue;
            }
            if (c == '`') {
                in_template = false;
                i += 1;
                continue;
            }
            if (c == '$' and i + 1 < text.len and text[i + 1] == '{') {
                if (template_top < template_depths.len) {
                    template_depths[template_top] = brace_depth;
                    template_top += 1;
                }
                brace_depth += 1;
                in_template = false;
                i += 2;
                continue;
            }
            i += 1;
            continue;
        }
        if (c == '/' and i + 1 < text.len) {
            const next = text[i + 1];
            if (next == '/') {
                i = if (ch.indexOfChar(text, '\n', i + 2)) |nl| nl + 1 else text.len;
                continue;
            }
            if (next == '*') {
                i = if (std.mem.indexOfPos(u8, text, i + 2, "*/")) |end| end + 2 else text.len;
                continue;
            }
        }
        if (c == '\'' or c == '"') {
            i += 1;
            while (i < text.len) {
                if (text[i] == '\\') {
                    i += 2;
                    continue;
                }
                const sc = text[i];
                i += 1;
                if (sc == c or sc == '\n') break;
            }
            continue;
        }
        if (c == '`') {
            in_template = true;
            i += 1;
            continue;
        }
        if (c == '{') {
            brace_depth += 1;
            i += 1;
            continue;
        }
        if (c == '}') {
            brace_depth -= 1;
            if (template_top > 0 and brace_depth == template_depths[template_top - 1]) {
                template_top -= 1;
                in_template = true;
            }
            i += 1;
            continue;
        }
        if (module_specifiers.ident_start_table[c]) {
            const start = i;
            i += 1;
            while (i < text.len and module_specifiers.ident_char_table[text[i]]) i += 1;
            const len = i - start;
            if (filter.matches(c, text[i - 1], len)) {
                const word = text[start..i];
                if (candidates.contains(word)) {
                    used.put(word, {}) catch {};
                    if (used.count() >= total) return;
                }
            }
        } else {
            i += 1;
        }
    }
}

/// Extract triple-slash directives from source start
fn extractTripleSlashDirectives(alloc: std.mem.Allocator, source: []const u8) ![][]const u8 {
    var directives = std.array_list.Managed([]const u8).init(alloc);
    // Pre-allocate small capacity — typical files have 0-3 directives.
    try directives.ensureTotalCapacity(2);
    var line_start: usize = 0;

    var i: usize = 0;
    while (i <= source.len) : (i += 1) {
        if (i == source.len or source[i] == '\n') {
            // Extract and trim line
            var start = line_start;
            var end = i;
            while (start < end and (source[start] == ' ' or source[start] == '\t' or source[start] == '\r')) start += 1;
            while (end > start and (source[end - 1] == ' ' or source[end - 1] == '\t' or source[end - 1] == '\r')) end -= 1;
            const trimmed = source[start..end];
            line_start = i + 1;

            if (trimmed.len >= 3 and trimmed[0] == '/' and trimmed[1] == '/' and trimmed[2] == '/') {
                // Inline char-by-char check: avoids three full ch.contains scans.
                // Look for "<reference ", "<amd-module ", "<amd-dependency ".
                const lt = ch.indexOfChar(trimmed, '<', 3) orelse continue;
                const tail = trimmed[lt..];
                if ((tail.len > 11 and std.mem.eql(u8, tail[0..11], "<reference ")) or
                    (tail.len > 12 and std.mem.eql(u8, tail[0..12], "<amd-module ")) or
                    (tail.len > 16 and std.mem.eql(u8, tail[0..16], "<amd-dependency ")))
                {
                    try directives.append(trimmed);
                }
            } else if (trimmed.len == 0 or (trimmed.len >= 2 and trimmed[0] == '/' and trimmed[1] == '/')) {
                continue;
            } else {
                break;
            }
        }
    }

    return directives.toOwnedSlice();
}

/// Append formatted leading comments directly to `out` without allocating an
/// intermediate comment buffer.
fn appendFormattedComments(out: *std.array_list.Managed(u8), comments: ?[]const []const u8, keep_comments: bool) !void {
    if (!keep_comments) return;
    const cmts = comments orelse return;
    if (cmts.len == 0) return;
    for (cmts) |c| {
        const t = ch.sliceTrimmed(c, 0, c.len);
        try out.appendSlice(t);
        try out.append('\n');
    }
}

/// Format leading comments — avoids allocation for the most common case (single comment).
fn formatComments(alloc: std.mem.Allocator, comments: ?[]const []const u8, keep_comments: bool) ![]const u8 {
    if (!keep_comments) return "";
    const cmts = comments orelse return "";
    if (cmts.len == 0) return "";

    // Fast path: single comment (very common)
    if (cmts.len == 1) {
        const raw = cmts[0];
        const t = ch.sliceTrimmed(raw, 0, raw.len);
        const buf = try alloc.alloc(u8, t.len + 1);
        @memcpy(buf[0..t.len], t);
        buf[t.len] = '\n';
        return buf;
    }

    // Two-pass approach: cache trimmed slices in a small stack-allocated array
    // when the count is reasonable, or a heap-allocated array otherwise. This
    // avoids running sliceTrimmed twice for each comment.
    var inline_buf: [8][]const u8 = undefined;
    const trimmed_slices = if (cmts.len <= inline_buf.len)
        inline_buf[0..cmts.len]
    else
        try alloc.alloc([]const u8, cmts.len);
    defer if (cmts.len > inline_buf.len) alloc.free(trimmed_slices);

    var total_len: usize = cmts.len; // newlines between + trailing
    for (cmts, 0..) |c, i| {
        const t = ch.sliceTrimmed(c, 0, c.len);
        trimmed_slices[i] = t;
        total_len += t.len;
    }

    const buf = try alloc.alloc(u8, total_len);
    // First slice — write without leading newline.
    @memcpy(buf[0..trimmed_slices[0].len], trimmed_slices[0]);
    var pos: usize = trimmed_slices[0].len;
    // Subsequent slices — newline-separated.
    for (trimmed_slices[1..]) |t| {
        buf[pos] = '\n';
        pos += 1;
        @memcpy(buf[pos..][0..t.len], t);
        pos += t.len;
    }
    buf[pos] = '\n';
    pos += 1;
    return buf[0..pos];
}

const ParsedImportResult = struct {
    default_name: ?[]const u8,
    named_items: []const []const u8,
    named_locals: []const []const u8,
    source: []const u8,
    is_type_only: bool,
    is_namespace: bool,
    is_import_equals: bool,
    namespace_name: ?[]const u8,
    attributes: []const u8,
};

/// Get parsed import components from a declaration's cached parsed_import.
fn getParsedImport(decl: Declaration) ?ParsedImportResult {
    const pi = decl.parsed_import orelse return null;
    return .{
        .default_name = pi.default_name,
        .named_items = pi.named_items,
        .named_locals = pi.named_locals,
        .source = pi.source,
        .is_type_only = pi.is_type_only,
        .is_namespace = pi.is_namespace,
        .is_import_equals = pi.is_import_equals,
        .namespace_name = pi.namespace_name,
        .attributes = pi.attributes,
    };
}

/// Extract all imported item names from an import declaration (for filtering).
/// Uses cached parsed_import when available to avoid re-parsing.
fn extractAllImportedItems(decl: Declaration) []const []const u8 {
    if (decl.parsed_import) |pi| {
        return pi.resolved_items;
    }
    return &.{};
}

/// Infer a variable's declared type and generated default from its initializer.
fn inferVariableDeclaration(alloc: std.mem.Allocator, decl: Declaration, kind: []const u8) !VariableInference {
    var default_val: ?[]const u8 = null;
    var documents_container = false;
    // Determine type annotation
    var type_annotation: []const u8 = decl.type_annotation;

    // A top-level `satisfies` supplies the type only without an annotation; a
    // `satisfies` inside quoted data is not an operator.
    const satisfies_type: ?[]const u8 = if (type_annotation.len == 0 and decl.value.len > 0 and ch.contains(decl.value, "satisfies"))
        type_inf.extractSatisfiesType(decl.value)
    else
        null;
    if (satisfies_type) |sat_type| {
        type_annotation = sat_type;
    } else if (!decl.preserve_type_annotation and type_annotation.len == 0 and decl.value.len > 0 and ch.endsWith(std.mem.trim(u8, decl.value, " \t\n\r"), "as const")) {
        type_annotation = try type_inf.inferNarrowTypeWithKeyConstants(alloc, decl.value, true, false, 0, decl.computed_key_constants);
    } else if (type_annotation.len == 0 and decl.value.len > 0 and std.mem.eql(u8, kind, "const")) {
        const trimmed_val = std.mem.trim(u8, decl.value, " \t\n\r");
        const is_container = trimmed_val.len > 0 and (trimmed_val[0] == '{' or trimmed_val[0] == '[');
        if (is_container) type_inf.enableCleanDefaultCollection();
        type_annotation = try type_inf.inferNarrowTypeWithKeyConstants(alloc, decl.value, !is_container, false, 0, decl.computed_key_constants);
    } else if (decl.preserve_type_annotation and type_annotation.len > 0 and decl.value.len > 0 and type_inf.isGenericType(type_annotation)) {
        const trimmed_val = std.mem.trim(u8, decl.value, " \t\n\r");
        if (trimmed_val.len > 0 and (trimmed_val[0] == '{' or trimmed_val[0] == '[')) {
            type_inf.enableCleanDefaultCollection();
            const value_for_default = if (ch.endsWith(trimmed_val, " as const"))
                std.mem.trim(u8, trimmed_val[0 .. trimmed_val.len - 9], " \t\n\r")
            else
                trimmed_val;
            _ = try type_inf.inferNarrowTypeWithKeyConstants(alloc, value_for_default, false, false, 0, decl.computed_key_constants);
        }
    } else if (!decl.preserve_type_annotation and type_annotation.len > 0 and decl.value.len > 0 and std.mem.eql(u8, kind, "const") and type_inf.isGenericType(type_annotation)) {
        const inferred = try type_inf.inferNarrowTypeWithKeyConstants(alloc, decl.value, true, false, 0, decl.computed_key_constants);
        if (!std.mem.eql(u8, inferred, "unknown")) {
            type_annotation = inferred;
        }
    } else if (type_annotation.len == 0 and decl.value.len > 0) {
        type_annotation = try type_inf.inferNarrowTypeWithKeyConstants(alloc, decl.value, std.mem.eql(u8, kind, "const"), false, 0, decl.computed_key_constants);
    }

    if (type_annotation.len == 0) type_annotation = "unknown";

    // Add @defaultValue JSDoc for widened declarations
    // Skip when value uses 'as const' — types are already narrow/self-documenting.
    // Cache the trimmed value so we don't trim a second time below.
    const val_trimmed_for_check = std.mem.trim(u8, decl.value, " \t\n\r");
    const has_as_const = ch.endsWith(val_trimmed_for_check, "as const");
    const has_broad_annotation = decl.preserve_type_annotation and decl.type_annotation.len > 0 and type_inf.isGenericType(decl.type_annotation);
    if (decl.value.len > 0 and (decl.type_annotation.len == 0 or has_broad_annotation) and (!has_as_const or has_broad_annotation)) {
        const trimmed_val = val_trimmed_for_check;

        if (!std.mem.eql(u8, kind, "const")) {
            // Length-first dispatch — three primitive types have distinct lengths
            // (string=6, number=6, boolean=7) so we can short-circuit before
            // running std.mem.eql on a non-matching annotation.
            const is_widened = switch (type_annotation.len) {
                6 => std.mem.eql(u8, type_annotation, "string") or std.mem.eql(u8, type_annotation, "number"),
                7 => std.mem.eql(u8, type_annotation, "boolean"),
                else => false,
            };
            if (is_widened and trimmed_val.len > 0) {
                default_val = trimmed_val;
            }
        } else if (trimmed_val.len > 0 and (trimmed_val[0] == '{' or trimmed_val[0] == '[')) {
            default_val = type_inf.consumeCleanDefault();
            documents_container = true;
        }
    }
    return .{ .type_annotation = type_annotation, .default_val = default_val, .is_container = documents_container };
}

/// Process a variable declaration for DTS output
pub fn processVariableDeclaration(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool) ![]const u8 {
    var inference: ?VariableInference = null;
    return processVariableDeclarationCached(alloc, decl, keep_comments, &inference);
}

/// What a variable's initializer contributes to its declaration. It does not
/// depend on the declaration's comments, so one inference serves both the
/// comment-free text used to find referenced imports and the emitted text.
pub const VariableInference = struct {
    type_annotation: []const u8,
    /// The generated `@defaultValue` content, before a comment can veto it.
    default_val: ?[]const u8,
    is_container: bool,
};

/// `processVariableDeclaration` that infers the initializer at most once per
/// `inference` slot: a filled slot is reused instead of inferring again.
pub fn processVariableDeclarationCached(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool, inference: *?VariableInference) ![]const u8 {
    if (decl.inference_error == .unsupported_value_flow) return error.UnsupportedValueFlow;
    const comments = try formatComments(alloc, decl.leading_comments, keep_comments);
    if (decl.type_annotation.len == 0 and decl.inferred_type.len > 0) {
        if (comments.len == 0) return decl.text;
        const output = try alloc.alloc(u8, comments.len + decl.text.len);
        @memcpy(output[0..comments.len], comments);
        @memcpy(output[comments.len..], decl.text);
        return output;
    }

    // Fast path: if we have type annotation and no value needing special inference
    if (decl.type_annotation.len > 0 and decl.value.len == 0) {
        if (comments.len == 0) return decl.text;
        const buf = try alloc.alloc(u8, comments.len + decl.text.len);
        @memcpy(buf[0..comments.len], comments);
        @memcpy(buf[comments.len..][0..decl.text.len], decl.text);
        return buf;
    }

    // Fast path: type annotation set + value exists but doesn't need special handling.
    // The scanner already built the correct DTS text using the type annotation,
    // so we can return it directly without type inference or value processing.
    if (decl.type_annotation.len > 0 and decl.value.len > 0) {
        // Cheaper "ends with as const" check that skips the trim allocation.
        // We just need to ignore trailing whitespace.
        var ve: usize = decl.value.len;
        while (ve > 0 and (decl.value[ve - 1] == ' ' or decl.value[ve - 1] == '\t' or
            decl.value[ve - 1] == '\n' or decl.value[ve - 1] == '\r')) : (ve -= 1)
        {}
        const ends_as_const = ve >= 8 and std.mem.eql(u8, decl.value[ve - 8 .. ve], "as const");
        // An explicit annotation stays the public type even with `satisfies`.
        if (!ends_as_const) {
            const kind: []const u8 = if (decl.modifiers) |mods| (if (mods.len > 0) mods[0] else "const") else "const";
            if (!std.mem.eql(u8, kind, "const") or !type_inf.isGenericType(decl.type_annotation)) {
                if (comments.len == 0) return decl.text;
                const buf = try alloc.alloc(u8, comments.len + decl.text.len);
                @memcpy(buf[0..comments.len], comments);
                @memcpy(buf[comments.len..][0..decl.text.len], decl.text);
                return buf;
            }
        }
    }

    // Variable kind from modifiers
    const kind: []const u8 = if (decl.modifiers) |mods| (if (mods.len > 0) mods[0] else "const") else "const";

    if (inference.* == null) inference.* = try inferVariableDeclaration(alloc, decl, kind);
    const type_annotation = inference.*.?.type_annotation;
    const is_container = inference.*.?.is_container;
    {
        var default_val = inference.*.?.default_val;

        // Skip generated @defaultValue if user already has one
        if (std.mem.indexOf(u8, comments, "@defaultValue") != null) {
            default_val = null;
        }

        if (default_val) |raw_default| {
            const dv = try comment_utils.escapeJsdocContent(alloc, raw_default);
            // Build the @defaultValue tag content using direct alloc
            const tag_max = 24 + dv.len * 4 + 16; // generous upper bound for multi-line
            const tag_mem = try alloc.alloc(u8, tag_max);
            var tp: usize = 0;

            if (std.mem.indexOfScalar(u8, dv, '\n')) |_| {
                const hdr = "@defaultValue\n * ```ts\n";
                @memcpy(tag_mem[tp..][0..hdr.len], hdr);
                tp += hdr.len;
                var line_iter = std.mem.splitScalar(u8, dv, '\n');
                while (line_iter.next()) |line| {
                    @memcpy(tag_mem[tp..][0..3], " * ");
                    tp += 3;
                    @memcpy(tag_mem[tp..][0..line.len], line);
                    tp += line.len;
                    tag_mem[tp] = '\n';
                    tp += 1;
                }
                @memcpy(tag_mem[tp..][0..6], " * ```");
                tp += 6;
            } else if (is_container) {
                @memcpy(tag_mem[tp..][0..15], "@defaultValue `");
                tp += 15;
                @memcpy(tag_mem[tp..][0..dv.len], dv);
                tp += dv.len;
                tag_mem[tp] = '`';
                tp += 1;
            } else {
                @memcpy(tag_mem[tp..][0..14], "@defaultValue ");
                tp += 14;
                @memcpy(tag_mem[tp..][0..dv.len], dv);
                tp += dv.len;
            }
            const default_tag = tag_mem[0..tp];

            // Build rebuilt output using direct alloc
            const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
            const decl_suffix_len = export_prefix.len + 8 + kind.len + 1 + decl.name.len + 2 + type_annotation.len + 1; // "declare " + kind + ' ' + name + ": " + type + ';'
            const rebuilt_max = comments.len + default_tag.len + decl_suffix_len + 64;
            const rbuf = try alloc.alloc(u8, rebuilt_max);
            var rp: usize = 0;

            // Try to merge into existing JSDoc comment block
            const closing_idx = std.mem.lastIndexOf(u8, comments, "*/");
            if (closing_idx != null and comments.len > 0) {
                const before_raw = comments[0..closing_idx.?];
                var end = before_raw.len;
                while (end > 0 and (before_raw[end - 1] == ' ' or before_raw[end - 1] == '\t' or before_raw[end - 1] == '\n' or before_raw[end - 1] == '\r')) : (end -= 1) {}
                const before = before_raw[0..end];
                if (before.len > 4 and ch.startsWith(before, "/** ") and std.mem.indexOfScalar(u8, before, '\n') == null) {
                    @memcpy(rbuf[rp..][0..7], "/**\n * ");
                    rp += 7;
                    @memcpy(rbuf[rp..][0 .. before.len - 4], before[4..]);
                    rp += before.len - 4;
                } else {
                    @memcpy(rbuf[rp..][0..before.len], before);
                    rp += before.len;
                }
                @memcpy(rbuf[rp..][0..4], "\n * ");
                rp += 4;
                @memcpy(rbuf[rp..][0..default_tag.len], default_tag);
                rp += default_tag.len;
                @memcpy(rbuf[rp..][0..5], "\n */\n");
                rp += 5;
            } else if (comments.len > 0) {
                const trimmed_cmt = std.mem.trim(u8, comments, " \t\n\r");
                const cmt_text = if (ch.startsWith(trimmed_cmt, "// "))
                    trimmed_cmt[3..]
                else if (ch.startsWith(trimmed_cmt, "//"))
                    trimmed_cmt[2..]
                else
                    trimmed_cmt;
                @memcpy(rbuf[rp..][0..7], "/**\n * ");
                rp += 7;
                @memcpy(rbuf[rp..][0..cmt_text.len], cmt_text);
                rp += cmt_text.len;
                @memcpy(rbuf[rp..][0..4], "\n * ");
                rp += 4;
                @memcpy(rbuf[rp..][0..default_tag.len], default_tag);
                rp += default_tag.len;
                @memcpy(rbuf[rp..][0..5], "\n */\n");
                rp += 5;
            } else {
                if (std.mem.indexOfScalar(u8, default_tag, '\n') != null) {
                    @memcpy(rbuf[rp..][0..7], "/**\n * ");
                    rp += 7;
                    @memcpy(rbuf[rp..][0..default_tag.len], default_tag);
                    rp += default_tag.len;
                    @memcpy(rbuf[rp..][0..5], "\n */\n");
                    rp += 5;
                } else {
                    @memcpy(rbuf[rp..][0..4], "/** ");
                    rp += 4;
                    @memcpy(rbuf[rp..][0..default_tag.len], default_tag);
                    rp += default_tag.len;
                    @memcpy(rbuf[rp..][0..4], " */\n");
                    rp += 4;
                }
            }

            @memcpy(rbuf[rp..][0..export_prefix.len], export_prefix);
            rp += export_prefix.len;
            @memcpy(rbuf[rp..][0..8], "declare ");
            rp += 8;
            @memcpy(rbuf[rp..][0..kind.len], kind);
            rp += kind.len;
            rbuf[rp] = ' ';
            rp += 1;
            @memcpy(rbuf[rp..][0..decl.name.len], decl.name);
            rp += decl.name.len;
            @memcpy(rbuf[rp..][0..2], ": ");
            rp += 2;
            @memcpy(rbuf[rp..][0..type_annotation.len], type_annotation);
            rp += type_annotation.len;
            rbuf[rp] = ';';
            rp += 1;
            return rbuf[0..rp];
        }
    }

    // Build final result with direct alloc
    const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
    const total = comments.len + export_prefix.len + 8 + kind.len + 1 + decl.name.len + 2 + type_annotation.len + 1;
    const buf = try alloc.alloc(u8, total);
    var pos: usize = 0;

    if (comments.len > 0) {
        @memcpy(buf[pos..][0..comments.len], comments);
        pos += comments.len;
    }
    @memcpy(buf[pos..][0..export_prefix.len], export_prefix);
    pos += export_prefix.len;
    @memcpy(buf[pos..][0..8], "declare ");
    pos += 8;
    @memcpy(buf[pos..][0..kind.len], kind);
    pos += kind.len;
    buf[pos] = ' ';
    pos += 1;
    @memcpy(buf[pos..][0..decl.name.len], decl.name);
    pos += decl.name.len;
    @memcpy(buf[pos..][0..2], ": ");
    pos += 2;
    @memcpy(buf[pos..][0..type_annotation.len], type_annotation);
    pos += type_annotation.len;
    buf[pos] = ';';
    pos += 1;

    return buf[0..pos];
}

/// Process an interface declaration for DTS output
fn processInterfaceDeclaration(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool) ![]const u8 {
    const comments = try formatComments(alloc, decl.leading_comments, keep_comments);

    // If the text already starts with proper keywords, use it
    if (ch.startsWith(decl.text, "export declare interface") or ch.startsWith(decl.text, "declare interface") or ch.startsWith(decl.text, "export default interface")) {
        if (comments.len == 0) return decl.text;
        const buf = try alloc.alloc(u8, comments.len + decl.text.len);
        @memcpy(buf[0..comments.len], comments);
        @memcpy(buf[comments.len..][0..decl.text.len], decl.text);
        return buf;
    }

    // Direct alloc: compute max size
    const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
    const extends_kw: []const u8 = if (decl.extends_clause.len > 0) " extends " else "";
    const body_start = ch.indexOfChar(decl.text, '{', 0);
    const body = if (body_start) |bi| decl.text[bi..] else "{}";
    const max_len = comments.len + export_prefix.len + "declare interface ".len +
        decl.name.len + decl.generics.len + extends_kw.len + decl.extends_clause.len + 1 + body.len;

    const buf = try alloc.alloc(u8, max_len);
    var pos: usize = 0;
    @memcpy(buf[pos..][0..comments.len], comments);
    pos += comments.len;
    @memcpy(buf[pos..][0..export_prefix.len], export_prefix);
    pos += export_prefix.len;
    const di = "declare interface ";
    @memcpy(buf[pos..][0..di.len], di);
    pos += di.len;
    @memcpy(buf[pos..][0..decl.name.len], decl.name);
    pos += decl.name.len;
    if (decl.generics.len > 0) {
        @memcpy(buf[pos..][0..decl.generics.len], decl.generics);
        pos += decl.generics.len;
    }
    if (decl.extends_clause.len > 0) {
        @memcpy(buf[pos..][0..extends_kw.len], extends_kw);
        pos += extends_kw.len;
        @memcpy(buf[pos..][0..decl.extends_clause.len], decl.extends_clause);
        pos += decl.extends_clause.len;
    }
    buf[pos] = ' ';
    pos += 1;
    @memcpy(buf[pos..][0..body.len], body);
    pos += body.len;

    return buf[0..pos];
}

/// Direct-emit a type alias declaration into `result` without intermediate allocations.
fn appendTypeDeclaration(result: *std.array_list.Managed(u8), decl: Declaration, keep_comments: bool) !void {
    if (result.items.len > 0) try result.append('\n');
    try appendFormattedComments(result, decl.leading_comments, keep_comments);
    if (ch.startsWith(decl.text, "import ")) {
        try result.appendSlice(decl.text);
        return;
    }
    if (decl.is_exported) {
        try result.appendSlice("export ");
    } else {
        try result.appendSlice("declare ");
    }
    if (ch.indexOf(decl.text, "type ", 0)) |type_idx| {
        const td = decl.text[type_idx..];
        var end = td.len;
        while (end > 0 and (td[end - 1] == ';' or td[end - 1] == ' ' or td[end - 1] == '\n' or td[end - 1] == '\r')) end -= 1;
        const type_def = td[0..end];
        try result.appendSlice(type_def);
        if (type_def.len > 0 and type_def[type_def.len - 1] != ';' and type_def[type_def.len - 1] != '}') {
            try result.append(';');
        }
    } else {
        try result.appendSlice("type ");
        try result.appendSlice(decl.name);
        try result.appendSlice(decl.generics);
        try result.appendSlice(" = any;");
    }
}

/// Process a type alias declaration for DTS output
fn processTypeDeclaration(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool) ![]const u8 {
    const comments = try formatComments(alloc, decl.leading_comments, keep_comments);
    if (ch.startsWith(decl.text, "import ")) {
        if (comments.len == 0) return decl.text;
        return std.fmt.allocPrint(alloc, "{s}{s}", .{ comments, decl.text });
    }

    const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
    const declare_prefix: []const u8 = if (!decl.is_exported) "declare " else "";

    // Extract type definition from original text
    var type_def: []const u8 = undefined;
    var fallback = false;
    if (ch.indexOf(decl.text, "type ", 0)) |type_idx| {
        var td = decl.text[type_idx..];
        var end = td.len;
        while (end > 0 and (td[end - 1] == ';' or td[end - 1] == ' ' or td[end - 1] == '\n' or td[end - 1] == '\r')) end -= 1;
        type_def = td[0..end];
    } else {
        fallback = true;
        type_def = ""; // unused, assembled below
    }

    // Calculate total length
    const needs_semi = if (!fallback)
        (type_def.len > 0 and type_def[type_def.len - 1] != ';' and type_def[type_def.len - 1] != '}')
    else
        true; // fallback " = any" always needs semi

    const body_len = if (!fallback) type_def.len else 5 + decl.name.len + decl.generics.len + 6; // "type " + name + generics + " = any"
    const total = comments.len + export_prefix.len + declare_prefix.len + body_len + @as(usize, if (needs_semi) 1 else 0);

    const buf = try alloc.alloc(u8, total);
    var pos: usize = 0;

    if (comments.len > 0) {
        @memcpy(buf[pos..][0..comments.len], comments);
        pos += comments.len;
    }
    if (export_prefix.len > 0) {
        @memcpy(buf[pos..][0..export_prefix.len], export_prefix);
        pos += export_prefix.len;
    }
    if (declare_prefix.len > 0) {
        @memcpy(buf[pos..][0..declare_prefix.len], declare_prefix);
        pos += declare_prefix.len;
    }

    if (!fallback) {
        @memcpy(buf[pos..][0..type_def.len], type_def);
        pos += type_def.len;
    } else {
        @memcpy(buf[pos..][0..5], "type ");
        pos += 5;
        @memcpy(buf[pos..][0..decl.name.len], decl.name);
        pos += decl.name.len;
        if (decl.generics.len > 0) {
            @memcpy(buf[pos..][0..decl.generics.len], decl.generics);
            pos += decl.generics.len;
        }
        @memcpy(buf[pos..][0..6], " = any");
        pos += 6;
    }

    if (needs_semi) {
        buf[pos] = ';';
        pos += 1;
    }

    return buf[0..pos];
}

/// Process an enum declaration for DTS output
fn processEnumDeclaration(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool) ![]const u8 {
    const comments = try formatComments(alloc, decl.leading_comments, keep_comments);

    const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
    var is_const = false;
    if (decl.modifiers) |mods| {
        for (mods) |m| {
            if (std.mem.eql(u8, m, "const")) {
                is_const = true;
                break;
            }
        }
    }
    const const_kw: []const u8 = if (is_const) "const " else "";
    const body_start = ch.indexOfChar(decl.text, '{', 0);
    const body = if (body_start) |bi| decl.text[bi..] else "{}";

    const buf = try alloc.alloc(u8, comments.len + export_prefix.len + "declare ".len +
        const_kw.len + "enum ".len + decl.name.len + 1 + body.len);
    var pos: usize = 0;
    @memcpy(buf[pos..][0..comments.len], comments);
    pos += comments.len;
    @memcpy(buf[pos..][0..export_prefix.len], export_prefix);
    pos += export_prefix.len;
    const dec = "declare ";
    @memcpy(buf[pos..][0..dec.len], dec);
    pos += dec.len;
    @memcpy(buf[pos..][0..const_kw.len], const_kw);
    pos += const_kw.len;
    const en = "enum ";
    @memcpy(buf[pos..][0..en.len], en);
    pos += en.len;
    @memcpy(buf[pos..][0..decl.name.len], decl.name);
    pos += decl.name.len;
    buf[pos] = ' ';
    pos += 1;
    @memcpy(buf[pos..][0..body.len], body);
    pos += body.len;

    return buf[0..pos];
}

/// Process a module/namespace declaration for DTS output
fn processModuleDeclaration(alloc: std.mem.Allocator, decl: Declaration, keep_comments: bool) ![]const u8 {
    const comments = try formatComments(alloc, decl.leading_comments, keep_comments);

    // Global augmentation
    if (ch.startsWith(decl.text, "declare global")) {
        if (comments.len == 0) return decl.text;
        var result = std.array_list.Managed(u8).init(alloc);
        try result.ensureTotalCapacity(comments.len + decl.text.len);
        try result.appendSlice(comments);
        try result.appendSlice(decl.text);
        return result.toOwnedSlice();
    }

    // Ambient module (quoted name)
    const is_ambient = decl.source_module.len > 0 or
        (decl.name.len > 0 and (decl.name[0] == '"' or decl.name[0] == '\'' or decl.name[0] == '`'));

    if (is_ambient) {
        // Direct alloc (no ArrayList overhead)
        const dm = "declare module ";
        const search_from = if (ch.indexOf(decl.text, decl.name, 0)) |ni| ni + decl.name.len else 0;
        const brace_idx_opt = ch.indexOfChar(decl.text, '{', search_from);
        const body_ambient = if (brace_idx_opt) |brace_idx| decl.text[brace_idx..] else ";";
        const space_len: usize = if (brace_idx_opt != null) 1 else 0;
        const total_ambient = comments.len + dm.len + decl.name.len + space_len + body_ambient.len;
        const buf_ambient = try alloc.alloc(u8, total_ambient);
        var ap: usize = 0;
        if (comments.len > 0) {
            @memcpy(buf_ambient[ap..][0..comments.len], comments);
            ap += comments.len;
        }
        @memcpy(buf_ambient[ap..][0..dm.len], dm);
        ap += dm.len;
        @memcpy(buf_ambient[ap..][0..decl.name.len], decl.name);
        ap += decl.name.len;
        if (brace_idx_opt != null) {
            buf_ambient[ap] = ' ';
            ap += 1;
        }
        @memcpy(buf_ambient[ap..][0..body_ambient.len], body_ambient);
        ap += body_ambient.len;
        return buf_ambient[0..ap];
    }

    // Regular namespace — direct alloc (no ArrayList overhead)
    const export_prefix: []const u8 = if (decl.is_exported) "export " else "";
    var has_declare = false;
    if (decl.modifiers) |mods| {
        for (mods) |m| {
            if (std.mem.eql(u8, m, "declare")) {
                has_declare = true;
                break;
            }
        }
    }
    const declare_kw: []const u8 = if (!has_declare) "declare " else "";
    const body = if (ch.indexOfChar(decl.text, '{', 0)) |brace_idx| decl.text[brace_idx..] else "{}";
    const ns = "namespace ";
    const total = comments.len + export_prefix.len + declare_kw.len + ns.len + decl.name.len + 1 + body.len;
    const buf = try alloc.alloc(u8, total);
    var pos: usize = 0;
    if (comments.len > 0) {
        @memcpy(buf[pos..][0..comments.len], comments);
        pos += comments.len;
    }
    @memcpy(buf[pos..][0..export_prefix.len], export_prefix);
    pos += export_prefix.len;
    @memcpy(buf[pos..][0..declare_kw.len], declare_kw);
    pos += declare_kw.len;
    @memcpy(buf[pos..][0..ns.len], ns);
    pos += ns.len;
    @memcpy(buf[pos..][0..decl.name.len], decl.name);
    pos += decl.name.len;
    buf[pos] = ' ';
    pos += 1;
    @memcpy(buf[pos..][0..body.len], body);
    pos += body.len;
    return buf[0..pos];
}

/// Main entry point: process declarations array into final .d.ts output.
/// `result_alloc` is used for the final output buffer (may differ from `alloc`
/// so the result can survive arena reset in FFI mode).
pub fn processDeclarations(
    alloc: std.mem.Allocator,
    result_alloc: std.mem.Allocator,
    declarations: []const Declaration,
    source_code: []const u8,
    keep_comments: bool,
    import_order: []const []const u8,
) ![]const u8 {
    return processDeclarationsInternal(alloc, result_alloc, declarations, source_code, keep_comments, import_order, null, .{});
}

/// Context-aware native emission. The legacy entrypoint retains its original
/// six arguments and byte-preserving module spelling.
pub fn processDeclarationsWithContext(
    alloc: std.mem.Allocator,
    result_alloc: std.mem.Allocator,
    declarations: []const Declaration,
    source_code: []const u8,
    keep_comments: bool,
    import_order: []const []const u8,
    context: *const module_specifiers.Context,
) ![]const u8 {
    return processDeclarationsInternal(alloc, result_alloc, declarations, source_code, keep_comments, import_order, context, .{});
}

/// Facts the scanner already established about the source. Supplying them
/// lets emission skip re-deriving them; omitted facts are computed as before.
pub const SourceFacts = struct {
    /// Whether the source has a top-level import/export (Scanner.external_module).
    external_module: ?bool = null,
    /// When false, skip `toOwnedSlice()` compaction (used when writing directly
    /// into a caller scratch buffer or arena).
    exact_owned_result: bool = true,
};

/// Emission for callers that just scanned `source_code` and can hand over the
/// scanner's facts. Output is identical to processDeclarations(WithContext).
pub fn processScannedDeclarations(
    alloc: std.mem.Allocator,
    result_alloc: std.mem.Allocator,
    declarations: []const Declaration,
    source_code: []const u8,
    keep_comments: bool,
    import_order: []const []const u8,
    context: ?*const module_specifiers.Context,
    facts: SourceFacts,
) ![]const u8 {
    return processDeclarationsInternal(alloc, result_alloc, declarations, source_code, keep_comments, import_order, context, facts);
}

fn processDeclarationsInternal(
    alloc: std.mem.Allocator,
    result_alloc: std.mem.Allocator,
    declarations: []const Declaration,
    source_code: []const u8,
    keep_comments: bool,
    import_order: []const []const u8,
    context: ?*const module_specifiers.Context,
    facts: SourceFacts,
) ![]const u8 {
    // Index-based grouping: store indices into the declarations array instead of
    // copying Declaration structs. A single allocation for the index array replaces
    // 9 separate ArrayList allocations, dramatically reducing overhead for small files.
    const GROUP_COUNT = 9;
    // Group order: imports(0), functions(1), variables(2), interfaces(3), types(4),
    //              classes(5), enums(6), modules(7), exports(8)
    var group_counts: [GROUP_COUNT]u32 = @splat(0);
    var estimated_output_len: usize = 512;

    // First pass: count declarations per group and estimate output bytes from actual
    // declaration text (avoids multi-MB over-allocation on implementation-heavy files).
    for (declarations) |d| {
        const g: usize = switch (d.kind) {
            .import_decl => 0,
            .function_decl => 1,
            .variable_decl => 2,
            .interface_decl => 3,
            .type_decl => 4,
            .class_decl => 5,
            .enum_decl => 6,
            .module_decl, .namespace_decl => 7,
            .export_decl => 8,
            .unknown_decl => continue,
        };
        group_counts[g] += 1;
        estimated_output_len += if (d.kind == .import_decl) @min(d.text.len, 1024) else d.text.len + 12;
        if (keep_comments) {
            if (d.leading_comments) |comments| {
                for (comments) |cm| estimated_output_len += cm.len + 2;
            }
        }
    }

    var result = std.array_list.Managed(u8).init(result_alloc);
    errdefer result.deinit();
    try result.ensureTotalCapacity(estimated_output_len + (estimated_output_len >> 2));

    // Extract triple-slash directives
    // Fast check: skip whitespace
    var si: usize = 0;
    while (si < source_code.len and ch.isWhitespace(source_code[si])) si += 1;
    if (si + 2 < source_code.len and source_code[si] == '/' and source_code[si + 1] == '/' and source_code[si + 2] == '/') {
        const directives = try extractTripleSlashDirectives(alloc, source_code);
        for (directives) |d| {
            if (result.items.len > 0) try result.append('\n');
            try result.appendSlice(d);
        }
    }

    // Compute offsets for each group in the flat index array. Reuse the
    // cumulative running total as the final size — saves one O(GROUP_COUNT)
    // pass over the counts.
    var group_offsets: [GROUP_COUNT]u32 = @splat(0);
    var total_indexed: u32 = 0;
    for (0..GROUP_COUNT) |g| {
        group_offsets[g] = total_indexed;
        total_indexed += group_counts[g];
    }

    // Single allocation for all group indices
    const group_indices = try alloc.alloc(u32, total_indexed);
    var write_pos: [GROUP_COUNT]u32 = @splat(0);
    @memcpy(&write_pos, &group_offsets);

    // Second pass: fill indices
    for (declarations, 0..) |d, di| {
        const g: usize = switch (d.kind) {
            .import_decl => 0,
            .function_decl => 1,
            .variable_decl => 2,
            .interface_decl => 3,
            .type_decl => 4,
            .class_decl => 5,
            .enum_decl => 6,
            .module_decl, .namespace_decl => 7,
            .export_decl => 8,
            .unknown_decl => continue,
        };
        group_indices[write_pos[g]] = @intCast(di);
        write_pos[g] += 1;
    }

    // Helper to get a group's slice of declaration indices
    const imports_idx = group_indices[group_offsets[0]..write_pos[0]];
    const functions_idx = group_indices[group_offsets[1]..write_pos[1]];
    const variables_idx = group_indices[group_offsets[2]..write_pos[2]];
    const interfaces_idx = group_indices[group_offsets[3]..write_pos[3]];
    const type_decls_idx = group_indices[group_offsets[4]..write_pos[4]];
    const classes_idx = group_indices[group_offsets[5]..write_pos[5]];
    const enums_idx = group_indices[group_offsets[6]..write_pos[6]];
    const modules_idx = group_indices[group_offsets[7]..write_pos[7]];
    const exports_idx = group_indices[group_offsets[8]..write_pos[8]];

    // Parse exports to track exported items — skip all export container allocations
    // when the file has no standalone `export { ... }` / `export default ...` statements.
    const exports_len = exports_idx.len;
    var exported_items = std.StringHashMap(void).init(alloc);
    var type_export_stmts = std.array_list.Managed([]const u8).init(alloc);
    var value_export_stmts = std.array_list.Managed([]const u8).init(alloc);
    var default_exports = std.array_list.Managed([]const u8).init(alloc);
    const use_export_map = exports_len > 16;
    var seen_exports_arr = std.array_list.Managed([]const u8).init(alloc);
    var seen_exports_map = std.StringHashMap(void).init(alloc);
    var stmt_buf = std.array_list.Managed(u8).init(alloc);
    if (exports_len > 0) {
        try exported_items.ensureTotalCapacity(@intCast(@max(exports_len * 4, 8)));
        try type_export_stmts.ensureTotalCapacity(@max(exports_len / 2, 2));
        try value_export_stmts.ensureTotalCapacity(@max(exports_len / 2, 2));
        if (!use_export_map) try seen_exports_arr.ensureTotalCapacity(@max(exports_len, 4));
        if (use_export_map) try seen_exports_map.ensureTotalCapacity(@intCast(exports_len));
        try stmt_buf.ensureTotalCapacity(256);
    }

    for (exports_idx) |eidx| {
        const decl = declarations[eidx];
        const comments = try formatComments(alloc, decl.leading_comments, keep_comments);

        if (ch.startsWith(decl.text, "export default")) {
            stmt_buf.clearRetainingCapacity();
            try stmt_buf.appendSlice(comments);
            try stmt_buf.appendSlice(decl.text);
            if (!ch.endsWith(decl.text, ";")) try stmt_buf.append(';');
            try default_exports.append(try alloc.dupe(u8, stmt_buf.items));
        } else {
            var export_text = ch.sliceTrimmed(decl.text, 0, decl.text.len);
            // Ensure semicolon
            if (!ch.endsWith(export_text, ";")) {
                stmt_buf.clearRetainingCapacity();
                try stmt_buf.appendSlice(export_text);
                try stmt_buf.append(';');
                export_text = try alloc.dupe(u8, stmt_buf.items);
            }

            // Extract exported items for tracking
            // Look for export { items } or export type { items }
            if (ch.indexOfChar(export_text, '{', 0)) |brace_s| {
                if (ch.indexOfChar(export_text, '}', brace_s)) |brace_e| {
                    const items_str = export_text[brace_s + 1 .. brace_e];
                    // splitScalar is faster than splitSequence for a 1-byte separator.
                    var iter = std.mem.splitScalar(u8, items_str, ',');
                    while (iter.next()) |item| {
                        const trimmed_item = ch.sliceTrimmed(item, 0, item.len);
                        if (trimmed_item.len > 0) {
                            try exported_items.put(trimmed_item, {});
                        }
                    }
                }
            }

            // Determine type-only-ness BEFORE concatenation. Checking
            // ch.contains on the full (comments + export_text) text scanned
            // arbitrarily long comment text on every export.
            const is_type_export = ch.startsWith(export_text, "export type");

            stmt_buf.clearRetainingCapacity();
            try stmt_buf.appendSlice(comments);
            try stmt_buf.appendSlice(export_text);
            const full_text = try alloc.dupe(u8, stmt_buf.items);

            var is_dup = false;
            if (use_export_map) {
                const gop = try seen_exports_map.getOrPut(full_text);
                is_dup = gop.found_existing;
            } else {
                const ft_len = full_text.len;
                for (seen_exports_arr.items) |seen| {
                    if (seen.len == ft_len and std.mem.eql(u8, seen, full_text)) {
                        is_dup = true;
                        break;
                    }
                }
                if (!is_dup) try seen_exports_arr.append(full_text);
            }
            if (!is_dup) {
                if (is_type_export) {
                    try type_export_stmts.append(full_text);
                } else {
                    try value_export_stmts.append(full_text);
                }
            }
        }
    }

    // Short-circuit: skip combined_words building and import map when there are no imports.
    // For import-free code (e.g. synthetic benchmarks), this avoids O(n) word
    // extraction across all declarations — a significant saving on large inputs.
    var processed_imports = std.array_list.Managed([]const u8).init(alloc);
    // Variable initializers inferred while collecting import references, by
    // declaration index, so emission does not infer them a second time.
    var variable_inferences: []?VariableInference = &.{};

    if (imports_idx.len > 0) {
        // Build set of imported identifier names (void values avoid storing ~350B Declaration structs).
        var all_imported_items_map = std.StringHashMap(void).init(alloc);
        try all_imported_items_map.ensureTotalCapacity(@intCast(@max(imports_idx.len * 4, 8)));
        var import_filter = ImportWordFilter{};
        for (imports_idx) |iidx| {
            const imp = declarations[iidx];
            const items = extractAllImportedItems(imp);
            for (items) |item| {
                try all_imported_items_map.put(item, {});
                import_filter.add(item);
            }
        }
        var used_import_items = std.StringHashMap(void).init(alloc);
        try used_import_items.ensureTotalCapacity(@intCast(@max(imports_idx.len * 4, 8)));

        // Check re-exports first so any re-exported import is marked used up front.
        var exp_iter = exported_items.keyIterator();
        while (exp_iter.next()) |key_ptr| {
            if (all_imported_items_map.contains(key_ptr.*)) {
                try used_import_items.put(key_ptr.*, {});
            }
        }

        // Collect references from every declaration emitted below, scanning only
        // for candidate imported names (skipping comments and string literals).
        variable_inferences = try alloc.alloc(?VariableInference, declarations.len);
        @memset(variable_inferences, null);
        if (all_imported_items_map.count() > used_import_items.count()) {
            for (declarations, 0..) |d, declaration_index| {
                if (used_import_items.count() >= all_imported_items_map.count()) break;
                switch (d.kind) {
                    .function_decl => {
                        collectUsedImportWords(&all_imported_items_map, import_filter, &used_import_items, d.text);
                    },
                    .variable_decl => {
                        collectUsedImportWords(&all_imported_items_map, import_filter, &used_import_items, d.text);
                        if (d.type_annotation.len > 0) {
                            if (d.text.len == 0) {
                                collectUsedImportWords(&all_imported_items_map, import_filter, &used_import_items, d.type_annotation);
                            }
                        } else if (d.value.len > 0) {
                            collectUsedImportWords(&all_imported_items_map, import_filter, &used_import_items, try processVariableDeclarationCached(alloc, d, false, &variable_inferences[declaration_index]));
                        }
                    },
                    .interface_decl, .type_decl, .class_decl, .enum_decl, .module_decl, .namespace_decl, .export_decl => {
                        collectUsedImportWords(&all_imported_items_map, import_filter, &used_import_items, d.text);
                    },
                    .import_decl, .unknown_decl => {},
                }
            }
        }

        // Filter and rebuild imports
        try processed_imports.ensureTotalCapacity(imports_idx.len);
        // Reusable buffer for building import statements
        var import_buf = std.array_list.Managed(u8).init(alloc);
        try import_buf.ensureTotalCapacity(256);
        var used_named = std.array_list.Managed([]const u8).init(alloc);
        try used_named.ensureTotalCapacity(16);

        for (imports_idx) |iidx| {
            const imp = declarations[iidx];
            // Preserve side-effect imports
            if (imp.is_side_effect) {
                const trimmed_imp = ch.sliceTrimmed(imp.text, 0, imp.text.len);
                import_buf.clearRetainingCapacity();
                try import_buf.appendSlice(trimmed_imp);
                if (!ch.endsWith(trimmed_imp, ";")) try import_buf.append(';');
                try processed_imports.append(try alloc.dupe(u8, import_buf.items));
                continue;
            }

            const parsed = getParsedImport(imp) orelse continue;

            const used_default = if (parsed.default_name) |dn| used_import_items.contains(dn) else false;
            const used_namespace = if (parsed.namespace_name) |name| used_import_items.contains(name) else false;
            if (parsed.is_import_equals) {
                if (used_default) {
                    const original = ch.sliceTrimmed(imp.text, 0, imp.text.len);
                    import_buf.clearRetainingCapacity();
                    try import_buf.appendSlice(original);
                    if (!ch.endsWith(original, ";")) try import_buf.append(';');
                    try processed_imports.append(try alloc.dupe(u8, import_buf.items));
                } else if (context != null and context.?.requiresImport(parsed.source)) {
                    import_buf.clearRetainingCapacity();
                    try import_buf.appendSlice("import ");
                    try module_specifiers.appendImportSourceLiteral(alloc, imp.text, &import_buf);
                    try import_buf.append(';');
                    try processed_imports.append(try alloc.dupe(u8, import_buf.items));
                }
                continue;
            }
            used_named.clearRetainingCapacity();

            if (parsed.named_locals.len == parsed.named_items.len) {
                for (parsed.named_items, parsed.named_locals) |item, local| {
                    if (used_import_items.contains(local)) {
                        try used_named.append(item);
                    }
                }
            } else {
                for (parsed.named_items) |item| {
                    var clean_item = item;
                    if (try module_specifiers.isTypeOnlyImportItem(alloc, clean_item)) {
                        clean_item = ch.sliceTrimmed(clean_item, 5, clean_item.len);
                    }
                    if (std.mem.lastIndexOf(u8, clean_item, " as ")) |as_idx| {
                        clean_item = ch.sliceTrimmed(clean_item, as_idx + 4, clean_item.len);
                    }
                    if (used_import_items.contains(clean_item)) {
                        try used_named.append(item);
                    }
                }
            }

            if (used_default or used_namespace or used_named.items.len > 0) {
                import_buf.clearRetainingCapacity();
                if (parsed.is_type_only) {
                    try import_buf.appendSlice("import type ");
                } else {
                    try import_buf.appendSlice("import ");
                }

                if (used_namespace and parsed.is_namespace) {
                    if (used_default) {
                        try import_buf.appendSlice(parsed.default_name.?);
                        try import_buf.appendSlice(", ");
                    }
                    try import_buf.appendSlice("* as ");
                    try import_buf.appendSlice(parsed.namespace_name.?);
                } else if (used_default) {
                    if (parsed.default_name) |dn| try import_buf.appendSlice(dn);
                    if (used_named.items.len > 0) {
                        try import_buf.appendSlice(", { ");
                        // Emit first item, then comma-prefixed subsequent items —
                        // skips the per-iteration `if (idx > 0)` branch.
                        try import_buf.appendSlice(used_named.items[0]);
                        for (used_named.items[1..]) |ni| {
                            try import_buf.appendSlice(", ");
                            try import_buf.appendSlice(ni);
                        }
                        try import_buf.appendSlice(" }");
                    }
                } else if (used_named.items.len > 0) {
                    try import_buf.appendSlice("{ ");
                    try import_buf.appendSlice(used_named.items[0]);
                    for (used_named.items[1..]) |ni| {
                        try import_buf.appendSlice(", ");
                        try import_buf.appendSlice(ni);
                    }
                    try import_buf.appendSlice(" }");
                }

                try import_buf.appendSlice(" from ");
                if (parsed.source.len > 0) {
                    try module_specifiers.appendDecodedImportSource(parsed.source, &import_buf);
                } else {
                    try module_specifiers.appendImportSourceLiteral(alloc, imp.text, &import_buf);
                }
                if (parsed.attributes.len > 0) {
                    try import_buf.append(' ');
                    try import_buf.appendSlice(parsed.attributes);
                }
                try import_buf.append(';');

                try processed_imports.append(try alloc.dupe(u8, import_buf.items));
            } else if (context != null and context.?.requiresImport(parsed.source)) {
                import_buf.clearRetainingCapacity();
                try import_buf.appendSlice("import ");
                if (parsed.source.len > 0) {
                    try module_specifiers.appendDecodedImportSource(parsed.source, &import_buf);
                } else {
                    try module_specifiers.appendImportSourceLiteral(alloc, imp.text, &import_buf);
                }
                if (parsed.attributes.len > 0) {
                    try import_buf.append(' ');
                    try import_buf.appendSlice(parsed.attributes);
                }
                try import_buf.append(';');
                try processed_imports.append(try alloc.dupe(u8, import_buf.items));
            }
        }

        // Sort imports by priority then locale-aware alphabetical.
        // Pre-compute priorities once (avoids re-scanning during O(n log n) sort).
        if (processed_imports.items.len > 1) {
            const default_priority = import_order.len;
            const priorities = try alloc.alloc(usize, processed_imports.items.len);
            for (processed_imports.items, 0..) |imp, pi| {
                // Locate the source-string slice. Single scan via indexOf for
                // the " from " marker, then dispatch on the quote byte we find
                // there — avoids two separate searches for the 7-byte needle.
                var src_start: usize = 0;
                var src_end: usize = imp.len;
                if (ch.indexOf(imp, " from ", 0)) |fi| {
                    var qi = fi + 6;
                    while (qi < imp.len and (imp[qi] == ' ' or imp[qi] == '\t')) qi += 1;
                    if (qi < imp.len and (imp[qi] == '\'' or imp[qi] == '"')) {
                        const quote = imp[qi];
                        src_start = qi + 1;
                        if (ch.indexOfChar(imp, quote, src_start)) |qe| src_end = qe;
                    }
                }
                const src = if (src_start < src_end) imp[src_start..src_end] else imp;
                var prio = default_priority;
                for (import_order, 0..) |p, idx| {
                    if (ch.indexOf(src, p, 0) != null) {
                        prio = idx;
                        break;
                    }
                }
                priorities[pi] = prio;
            }

            // Sort import indices by (priority, locale-order)
            const indices = try alloc.alloc(usize, processed_imports.items.len);
            for (0..indices.len) |ii| indices[ii] = ii;

            const SortCtx2 = struct {
                prios: []const usize,
                items: []const []const u8,

                fn charSortKey(c_val: u8) u32 {
                    if (c_val >= 'a' and c_val <= 'z') return @as(u32, c_val - 'a') * 4 + 1000;
                    if (c_val >= 'A' and c_val <= 'Z') return @as(u32, c_val - 'A') * 4 + 1001;
                    if (c_val >= '0' and c_val <= '9') return @as(u32, c_val - '0') + 500;
                    return @as(u32, c_val);
                }
            };

            const sort_ctx = SortCtx2{ .prios = priorities, .items = processed_imports.items };
            std.mem.sort(usize, indices, sort_ctx, struct {
                fn lessThan(ctx: SortCtx2, ai: usize, bi: usize) bool {
                    if (ctx.prios[ai] != ctx.prios[bi]) return ctx.prios[ai] < ctx.prios[bi];
                    const a = ctx.items[ai];
                    const b = ctx.items[bi];
                    const min_len = @min(a.len, b.len);
                    for (0..min_len) |i| {
                        const ak = SortCtx2.charSortKey(a[i]);
                        const bk = SortCtx2.charSortKey(b[i]);
                        if (ak != bk) return ak < bk;
                    }
                    return a.len < b.len;
                }
            }.lessThan);

            // Reorder in-place using sorted indices
            const sorted = try alloc.alloc([]const u8, processed_imports.items.len);
            for (indices, 0..) |idx_val, di| sorted[di] = processed_imports.items[idx_val];
            @memcpy(processed_imports.items, sorted);
        }
    }

    // Emit imports
    for (processed_imports.items) |imp| {
        if (result.items.len > 0) try result.append('\n');
        try result.appendSlice(imp);
    }

    // Emit type exports
    for (type_export_stmts.items) |stmt| {
        if (result.items.len > 0) try result.append('\n');
        try result.appendSlice(stmt);
    }

    // Emit declaration groups: functions, variables, interfaces, types, classes, enums, modules
    const decl_group_indices = [_][]const u32{
        functions_idx,
        variables_idx,
        interfaces_idx,
        type_decls_idx,
        classes_idx,
        enums_idx,
        modules_idx,
    };

    for (decl_group_indices) |group_idx| {
        for (group_idx) |didx| {
            const decl = declarations[didx];
            switch (decl.kind) {
                .function_decl, .class_decl => {
                    // Direct emit: write comments + text straight to result buffer
                    // avoiding intermediate allocation + double copy
                    if (decl.text.len == 0) continue;
                    if (result.items.len > 0) try result.append('\n');
                    try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                    try result.appendSlice(decl.text);
                },
                .variable_decl => {
                    if (decl.inference_error == .unsupported_value_flow) return error.UnsupportedValueFlow;
                    // Fast direct-emit paths: skip intermediate comments/declaration allocations.
                    var direct_text = false;
                    if (decl.type_annotation.len == 0 and decl.inferred_type.len > 0) {
                        direct_text = true;
                    } else if (decl.type_annotation.len > 0 and decl.value.len == 0) {
                        direct_text = true;
                    } else if (decl.type_annotation.len > 0 and decl.value.len > 0) {
                        var ve: usize = decl.value.len;
                        while (ve > 0 and (decl.value[ve - 1] == ' ' or decl.value[ve - 1] == '\t' or
                            decl.value[ve - 1] == '\n' or decl.value[ve - 1] == '\r')) : (ve -= 1)
                        {}
                        const ends_as_const = ve >= 8 and std.mem.eql(u8, decl.value[ve - 8 .. ve], "as const");
                        if (!ends_as_const) {
                            const kind: []const u8 = if (decl.modifiers) |mods| (if (mods.len > 0) mods[0] else "const") else "const";
                            if (!std.mem.eql(u8, kind, "const") or !type_inf.isGenericType(decl.type_annotation)) {
                                direct_text = true;
                            }
                        }
                    }
                    if (direct_text) {
                        if (decl.text.len > 0) {
                            if (result.items.len > 0) try result.append('\n');
                            try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                            try result.appendSlice(decl.text);
                        }
                    } else {
                        var uncached: ?VariableInference = null;
                        const slot = if (didx < variable_inferences.len) &variable_inferences[didx] else &uncached;
                        const kind: []const u8 = if (decl.modifiers) |mods| (if (mods.len > 0) mods[0] else "const") else "const";
                        if (slot.* == null) slot.* = try inferVariableDeclaration(alloc, decl, kind);
                        const inf = slot.*.?;
                        // A generated @defaultValue is emitted whether or not source
                        // comments are kept; only a declaration without one can
                        // skip the full comment-merging path.
                        if (inf.default_val == null) {
                            if (result.items.len > 0) try result.append('\n');
                            try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                            if (decl.is_exported) try result.appendSlice("export ");
                            try result.appendSlice("declare ");
                            try result.appendSlice(kind);
                            try result.append(' ');
                            try result.appendSlice(decl.name);
                            try result.appendSlice(": ");
                            try result.appendSlice(inf.type_annotation);
                            try result.append(';');
                        } else {
                            const processed = try processVariableDeclarationCached(alloc, decl, keep_comments, slot);
                            if (processed.len > 0) {
                                if (result.items.len > 0) try result.append('\n');
                                try result.appendSlice(processed);
                            }
                        }
                    }
                },
                .interface_decl => {
                    // Fast paths: zero-copy `export interface ...` / `interface ...` slices
                    // or pre-formatted `export declare interface ...` emit straight into result.
                    if (decl.text.len > 0 and ch.startsWith(decl.text, "export interface ")) {
                        if (result.items.len > 0) try result.append('\n');
                        try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                        try result.appendSlice("export declare ");
                        try result.appendSlice(decl.text[7..]);
                    } else if (decl.text.len > 0 and ch.startsWith(decl.text, "interface ")) {
                        if (result.items.len > 0) try result.append('\n');
                        try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                        try result.appendSlice("declare ");
                        try result.appendSlice(decl.text);
                    } else if (decl.text.len > 0 and (ch.startsWith(decl.text, "export declare interface") or
                        ch.startsWith(decl.text, "declare interface") or
                        ch.startsWith(decl.text, "export default interface")))
                    {
                        if (result.items.len > 0) try result.append('\n');
                        try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                        try result.appendSlice(decl.text);
                    } else {
                        const processed = try processInterfaceDeclaration(alloc, decl, keep_comments);
                        if (processed.len > 0) {
                            if (result.items.len > 0) try result.append('\n');
                            try result.appendSlice(processed);
                        }
                    }
                },
                .type_decl => {
                    try appendTypeDeclaration(&result, decl, keep_comments);
                },
                .enum_decl => {
                    // Fast path: text already has correct keywords → direct emit
                    if (decl.text.len > 0 and ch.startsWith(decl.text, "declare ")) {
                        if (result.items.len > 0) try result.append('\n');
                        try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                        if (decl.is_exported) try result.appendSlice("export ");
                        try result.appendSlice(decl.text);
                    } else {
                        const processed = try processEnumDeclaration(alloc, decl, keep_comments);
                        if (processed.len > 0) {
                            if (result.items.len > 0) try result.append('\n');
                            try result.appendSlice(processed);
                        }
                    }
                },
                .module_decl, .namespace_decl => {
                    // Fast path: text already has correct keywords → direct emit
                    if (decl.text.len > 0 and (ch.startsWith(decl.text, "export declare namespace") or
                        ch.startsWith(decl.text, "declare namespace") or
                        ch.startsWith(decl.text, "declare module")))
                    {
                        if (result.items.len > 0) try result.append('\n');
                        try appendFormattedComments(&result, decl.leading_comments, keep_comments);
                        try result.appendSlice(decl.text);
                    } else {
                        const processed = try processModuleDeclaration(alloc, decl, keep_comments);
                        if (processed.len > 0) {
                            if (result.items.len > 0) try result.append('\n');
                            try result.appendSlice(processed);
                        }
                    }
                },
                else => {},
            }
        }
    }

    // Emit value exports
    for (value_export_stmts.items) |stmt| {
        if (result.items.len > 0) try result.append('\n');
        try result.appendSlice(stmt);
    }

    // Emit default exports last
    for (default_exports.items) |stmt| {
        if (result.items.len > 0) try result.append('\n');
        try result.appendSlice(stmt);
    }

    const source_is_module = if (exports_idx.len == 0)
        facts.external_module orelse try references.isExternalModuleSource(alloc, source_code)
    else
        false;
    if (source_is_module) {
        // A private importable declaration always needs the boundary; only
        // otherwise does the emitted text have to be checked for its own
        // top-level import/export.
        var needs_boundary = false;
        var has_emitted_export = processed_imports.items.len > 0 or type_export_stmts.items.len > 0 or value_export_stmts.items.len > 0 or default_exports.items.len > 0;
        for (declarations) |declaration| {
            if (references.isPrivateImportableDeclaration(declaration)) {
                needs_boundary = true;
                break;
            }
            if (declaration.is_exported and declaration.kind != .import_decl and declaration.kind != .unknown_decl and declaration.text.len > 0) {
                has_emitted_export = true;
            }
        }
        if (!needs_boundary and !has_emitted_export) needs_boundary = !try references.emittedTextIsExternalModule(alloc, result.items);
        if (needs_boundary) {
            if (result.items.len > 0) try result.append('\n');
            try result.appendSlice("export {};");
        }
    }

    if (context) |resolved| {
        const is_noop_preserve = resolved.delivered_sources == null and
            std.mem.eql(u8, resolved.wire.moduleSpecifierMode, "preserve") and
            resolved.wire.rewrites.len == 0;
        if (!is_noop_preserve) {
            const contextual_output = try module_specifiers.rewrite(alloc, result.items, resolved);
            defer alloc.free(contextual_output);
            result.clearRetainingCapacity();
            try result.appendSlice(contextual_output);
        }
    }

    // Append null terminator so FFI callers get a C string without extra copy.
    // Returned slice length does NOT include the null byte.
    // Arena callers (result_alloc == alloc) avoid toOwnedSlice()'s failed-resize full copy.
    const content_len = result.items.len;
    try result.append(0);
    if (!facts.exact_owned_result or result_alloc.ptr == alloc.ptr) return result.items[0..content_len];
    const owned = try result.toOwnedSlice();
    return owned[0..content_len];
}

// --- Tests ---
test "isWordInText" {
    try std.testing.expect(isWordInText("Foo", "const x: Foo = 1"));
    try std.testing.expect(!isWordInText("Foo", "const x: FooBar = 1"));
    try std.testing.expect(isWordInText("Bar", "type X = Bar | Baz"));
    try std.testing.expect(!isWordInText("ar", "type X = Bar | Baz"));
}

test "extractTripleSlashDirectives" {
    const alloc = std.testing.allocator;
    {
        const source = "/// <reference types=\"node\" />\nimport { foo } from 'bar';";
        const directives = try extractTripleSlashDirectives(alloc, source);
        defer alloc.free(directives);
        try std.testing.expectEqual(@as(usize, 1), directives.len);
        try std.testing.expectEqualStrings("/// <reference types=\"node\" />", directives[0]);
    }
}

test "extractTripleSlashDirectives recognizes amd-module and amd-dependency" {
    const alloc = std.testing.allocator;
    const src = "/// <amd-module name=\"m\" />\n/// <amd-dependency path=\"./d\" />\nexport {};";
    const directives = try extractTripleSlashDirectives(alloc, src);
    defer alloc.free(directives);
    try std.testing.expectEqual(@as(usize, 2), directives.len);
    try std.testing.expect(std.mem.indexOf(u8, directives[0], "amd-module") != null);
    try std.testing.expect(std.mem.indexOf(u8, directives[1], "amd-dependency") != null);
}

test "extractTripleSlashDirectives skips triple-slash comments without `<` (fast pre-filter)" {
    const alloc = std.testing.allocator;
    const src = "/// just a comment, no angle bracket\nexport {};";
    const directives = try extractTripleSlashDirectives(alloc, src);
    defer alloc.free(directives);
    try std.testing.expectEqual(@as(usize, 0), directives.len);
}

test "extractTripleSlashDirectives stops at first non-comment statement" {
    const alloc = std.testing.allocator;
    const src = "/// <reference types=\"node\" />\nexport const x = 1;\n/// <reference types=\"bun\" />";
    const directives = try extractTripleSlashDirectives(alloc, src);
    defer alloc.free(directives);
    try std.testing.expectEqual(@as(usize, 1), directives.len);
    try std.testing.expect(std.mem.indexOf(u8, directives[0], "node") != null);
}
