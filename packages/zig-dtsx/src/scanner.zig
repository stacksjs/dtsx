/// Core TypeScript declaration scanner.
/// Single-pass character-by-character scanner that extracts declarations
/// and builds DTS text inline. Port of scanner.ts (~3200 lines).
const std = @import("std");
const ch = @import("char_utils.zig");
const lexical = @import("lexical.zig");
const module_syntax = @import("module_specifiers.zig");
const types = @import("types.zig");
const initializer_types = @import("initializer_type_spans.zig");
const declaration_refs = @import("declaration_references.zig");
const value_inference = @import("value_inference.zig");
const Declaration = types.Declaration;
const DeclarationKind = types.DeclarationKind;
const Allocator = std.mem.Allocator;

/// Comptime-optimized word comparison: uses integer casts for power-of-2 sizes (1/2/4/8 bytes).
inline fn comptime_match(comptime N: usize, src: *const [N]u8, comptime word: []const u8) bool {
    // Use integer comparison for power-of-2 sizes (u8, u16, u32, u64)
    if (N == 1 or N == 2 or N == 4 or N == 8) {
        const T = @Int(.unsigned, N * 8);
        const expected: T = comptime blk: {
            var val: T = 0;
            for (word, 0..) |b, i| {
                val |= @as(T, b) << @intCast(i * 8);
            }
            break :blk val;
        };
        return @as(*align(1) const T, @ptrCast(src)).* == expected;
    }
    return std.mem.eql(u8, src, word);
}

/// Result of scanning: declarations + non-exported types
pub const ScanResult = struct {
    declarations: std.array_list.Managed(Declaration),
    non_exported_types: std.StringHashMap(Declaration),
};

/// The main scanner state
pub const Scanner = struct {
    source: []const u8,
    pos: usize,
    len: usize,
    allocator: Allocator,
    declarations: std.array_list.Managed(Declaration),
    /// Lazy-initialized: only allocated on first insertion to avoid overhead for
    /// files that have no non-exported types or overloaded functions.
    non_exported_types: std.StringHashMap(Declaration),
    class_helper_counter: usize = 0,
    non_exported_function_groups: std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)) = .empty,
    private_type_groups: std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)) = .empty,
    func_body_indices: std.AutoHashMap(usize, void),
    non_exported_types_inited: bool,
    func_body_indices_inited: bool,
    keep_comments: bool,
    isolated_declarations: bool,
    external_module: bool = false,
    has_unknown_top_level_stmt: bool = false,
    has_non_exported_ambient_var: bool = false,
    pending_error: ?anyerror = null,
    binding_name_counter: usize = 0,
    inference_sources: []const module_syntax.InferenceSource = &.{},
    class_fields: ?*std.StringHashMap([]const u8) = null,
    class_name: []const u8 = "",
    constructor_fields: std.array_list.Managed(@import("semantic_context.zig").PendingConstructorField),
    constructor_namespaces: std.array_list.Managed(@import("semantic_context.zig").ConstructorNamespace),
    constructor_namespace: ?usize = null,
    occupied_constructor_markers: std.StringHashMapUnmanaged(void) = .empty,
    constructor_marker_names_loaded: bool = false,
    member_return_marker_checked: bool = false,
    has_member_return_marker: bool = false,
    has_dtsx_prefix: ?bool = null,
    /// Start offset of the class member being read, for lazy `@defaultValue` doc extraction.
    member_start_pos: ?usize = null,
    class_receiver_static: bool = false,
    class_returns: ?*std.array_list.Managed(@import("semantic_context.zig").PendingReturn) = null,
    /// Whole-source declaration-syntax tokens, lexed once and shared by every
    /// whole-source analysis (module detection, expandos, call inference).
    source_tokens: ?[]const module_syntax.SyntaxToken = null,
    initializer_type_reader: ?initializer_types.Reader = null,
    jsx_reader: ?lexical.JsxReader = null,
    jsx_syntax: ?bool = null,
    regex_cursor: ?*lexical.RegexCursor = null,
    last_trivia_end: usize = 0,
    last_trivia_had_comment: bool = false,

    pub fn init(allocator: Allocator, source: []const u8, keep_comments: bool, isolated_declarations: bool) Scanner {
        // Pre-size declarations: avoid both mid-scan reallocs on dense files
        // (~1 decl / 100 bytes) and multi-MB over-allocation on huge implementation files.
        var declarations = std.array_list.Managed(Declaration).init(allocator);
        declarations.ensureTotalCapacity(@min(@max(source.len / 100, 16), 512)) catch {};
        return .{
            .source = source,
            .pos = 0,
            .len = source.len,
            .allocator = allocator,
            .declarations = declarations,
            .non_exported_types = std.StringHashMap(Declaration).init(allocator),
            .func_body_indices = std.AutoHashMap(usize, void).init(allocator),
            .non_exported_types_inited = false,
            .func_body_indices_inited = false,
            .keep_comments = keep_comments,
            .constructor_fields = std.array_list.Managed(@import("semantic_context.zig").PendingConstructorField).init(allocator),
            .constructor_namespaces = std.array_list.Managed(@import("semantic_context.zig").ConstructorNamespace).init(allocator),
            .isolated_declarations = isolated_declarations,
        };
    }

    pub fn deinit(self: *Scanner) void {
        if (self.regex_cursor) |cursor| {
            cursor.deinit();
            self.allocator.destroy(cursor);
        }
        if (self.jsx_reader) |*reader| reader.deinit();
        if (self.initializer_type_reader) |*reader| reader.deinit();
        if (self.source_tokens) |tokens| self.allocator.free(tokens);
        self.declarations.deinit();
        self.constructor_fields.deinit();
        for (self.constructor_namespaces.items) |*scope| {
            scope.bindings.deinit();
            scope.exports.deinit();
            scope.annotated_values.deinit();
        }
        self.constructor_namespaces.deinit();
        self.occupied_constructor_markers.deinit(self.allocator);
        if (self.non_exported_types_inited) self.non_exported_types.deinit();
        if (self.func_body_indices_inited) self.func_body_indices.deinit();
        var groups = self.non_exported_function_groups.valueIterator();
        while (groups.next()) |group| group.deinit();
        self.non_exported_function_groups.deinit(self.allocator);
        var type_groups = self.private_type_groups.valueIterator();
        while (type_groups.next()) |group| group.deinit();
        self.private_type_groups.deinit(self.allocator);
    }

    /// Lazy-put into non_exported_types (initializes the map on first use)
    pub fn putNonExportedType(self: *Scanner, name: []const u8, decl: Declaration) void {
        if (!self.non_exported_types_inited) {
            self.non_exported_types_inited = true;
        }
        const type_only = decl.kind == .interface_decl or decl.kind == .type_decl;
        if (type_only) {
            const group = self.private_type_groups.getOrPut(self.allocator, name) catch |err| {
                self.pending_error = err;
                return;
            };
            if (!group.found_existing) group.value_ptr.* = std.array_list.Managed(Declaration).init(self.allocator);
            group.value_ptr.append(decl) catch |err| {
                self.pending_error = err;
                return;
            };
            if (self.non_exported_types.get(name)) |previous| {
                if (previous.kind == .variable_decl or previous.kind == .function_decl) return;
            }
        }
        self.non_exported_types.put(name, decl) catch |err| {
            self.pending_error = err;
        };
    }

    pub fn putNonExportedFunction(self: *Scanner, decl: Declaration) !void {
        self.non_exported_types_inited = true;
        try self.non_exported_types.put(decl.name, decl);
        const group = try self.non_exported_function_groups.getOrPut(self.allocator, decl.name);
        if (!group.found_existing) group.value_ptr.* = std.array_list.Managed(Declaration).init(self.allocator);
        try group.value_ptr.append(decl);
    }

    /// Lazy-put into func_body_indices (initializes on first use)
    pub fn putFuncBodyIndex(self: *Scanner, idx: usize) void {
        if (!self.func_body_indices_inited) {
            self.func_body_indices_inited = true;
        }
        self.func_body_indices.put(idx, {}) catch {};
    }

    // ========================================================================
    // Primitive scanning helpers (port of scanner.ts lines 70-588)
    // ========================================================================

    /// Slice source[start..end) with leading/trailing whitespace trimmed
    pub fn sliceTrimmed(self: *const Scanner, start: usize, end: usize) []const u8 {
        return ch.sliceTrimmed(self.source, start, end);
    }

    /// Skip whitespace and comments (line and block)
    pub fn skipWhitespaceAndComments(self: *Scanner) void {
        const start = self.pos;
        var pos = start;
        const len = self.len;
        if (pos >= len) return;
        const src = self.source;
        var c = src[pos];
        if (c != ch.CH_SPACE and c != ch.CH_TAB and c != ch.CH_LF and c != ch.CH_CR and c != ch.CH_SLASH) return;

        var saw_comment = false;
        while (true) {
            while (c == ch.CH_SPACE or c == ch.CH_TAB or c == ch.CH_LF or c == ch.CH_CR) {
                pos += 1;
                if (pos >= len) {
                    self.pos = pos;
                    self.last_trivia_had_comment = if (start == self.last_trivia_end) (self.last_trivia_had_comment or saw_comment) else saw_comment;
                    self.last_trivia_end = pos;
                    return;
                }
                c = src[pos];
            }
            if (c == ch.CH_SLASH and pos + 1 < len) {
                const next = src[pos + 1];
                if (next == ch.CH_SLASH) {
                    saw_comment = true;
                    // Line comment — SIMD scan via indexOfChar.
                    pos = @min(ch.lineCommentEnd(src, pos + 2) + 1, len);
                    if (pos >= len) {
                        self.pos = pos;
                        self.last_trivia_had_comment = true;
                        self.last_trivia_end = pos;
                        return;
                    }
                    c = src[pos];
                    continue;
                }
                if (next == ch.CH_STAR) {
                    saw_comment = true;
                    // Block comment — `*/` is two specific bytes; the SIMD
                    // first-byte scan in indexOf handles this efficiently.
                    if (ch.indexOf(src, "*/", pos + 2)) |e| {
                        pos = e + 2;
                        if (pos >= len) {
                            self.pos = pos;
                            self.last_trivia_had_comment = true;
                            self.last_trivia_end = pos;
                            return;
                        }
                        c = src[pos];
                        continue;
                    } else {
                        self.pending_error = error.InvalidContext;
                        self.pos = len;
                        self.last_trivia_had_comment = true;
                        self.last_trivia_end = len;
                        return;
                    }
                }
            }
            self.pos = pos;
            if (pos > start) {
                self.last_trivia_had_comment = if (start == self.last_trivia_end) (self.last_trivia_had_comment or saw_comment) else saw_comment;
                self.last_trivia_end = pos;
            }
            return;
        }
    }

    /// Skip past a quoted string (single or double quote).
    /// Uses SIMD to find quote/backslash in 16-byte chunks.
    pub fn skipString(self: *Scanner, quote: u8) void {
        self.pos += 1; // skip opening quote
        const src = self.source;
        const len = self.len;
        var pos = self.pos;

        while (pos < len) {
            // SIMD: scan 16 bytes at a time for quote or backslash
            while (pos + 16 <= len) {
                const chunk: @Vector(16, u8) = src[pos..][0..16].*;
                const quote_vec: @Vector(16, u8) = @splat(quote);
                const bs_vec: @Vector(16, u8) = @splat(ch.CH_BACKSLASH);
                const match_mask = (chunk == quote_vec) | (chunk == bs_vec);
                if (@reduce(.Or, match_mask)) {
                    // Found a quote or backslash in this chunk — find first match
                    const match_bits: u16 = @bitCast(match_mask);
                    const offset = @ctz(match_bits);
                    pos += offset;
                    break;
                }
                pos += 16;
            }

            // Scalar fallback for remaining bytes or after SIMD found a match
            if (pos >= len) break;
            const c = src[pos];
            if (c == quote) {
                self.pos = pos + 1;
                return;
            }
            if (c == ch.CH_BACKSLASH) {
                if (pos + 1 >= len) {
                    self.pending_error = error.InvalidContext;
                    self.pos = len;
                    return;
                }
                pos += 2; // skip escaped character
                continue;
            }
            pos += 1;
        }
        self.pending_error = error.InvalidContext;
        self.pos = len;
    }

    /// Skip past a template literal (backtick string with ${} interpolation).
    /// Uses SIMD to scan 16 bytes at a time for structural characters.
    pub fn skipTemplateLiteral(self: *Scanner) void {
        self.pos += 1; // skip opening backtick
        const src = self.source;
        const len = self.len;
        var pos = self.pos;
        var depth: usize = 0;

        while (pos < len) {
            // SIMD fast-skip when at depth 0: scan for backtick, backslash, or $
            // At depth > 0: also scan for }
            if (depth == 0) {
                while (pos + 16 <= len) {
                    const chunk: @Vector(16, u8) = src[pos..][0..16].*;
                    const match_mask = (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKSLASH))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_DOLLAR)));
                    if (@reduce(.Or, match_mask)) {
                        const bits: u16 = @bitCast(match_mask);
                        pos += @ctz(bits);
                        break;
                    }
                    pos += 16;
                }
            } else {
                while (pos + 16 <= len) {
                    const chunk: @Vector(16, u8) = src[pos..][0..16].*;
                    const match_mask = (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKSLASH))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_DOLLAR))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SQUOTE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_DQUOTE)));
                    if (@reduce(.Or, match_mask)) {
                        const bits: u16 = @bitCast(match_mask);
                        pos += @ctz(bits);
                        break;
                    }
                    pos += 16;
                }
            }

            if (pos >= len) break;
            const c = src[pos];
            if (c == ch.CH_BACKSLASH) {
                if (pos + 1 >= len) {
                    self.pending_error = error.InvalidContext;
                    self.pos = len;
                    return;
                }
                pos += 2; // skip escaped char
                continue;
            }
            if (c == ch.CH_BACKTICK and depth == 0) {
                self.pos = pos + 1;
                return;
            }
            if (depth > 0 and (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE)) {
                self.pos = pos;
                self.skipString(c);
                pos = self.pos;
                continue;
            }
            if (depth > 0 and c == ch.CH_BACKTICK) {
                self.pos = pos;
                self.skipTemplateLiteral();
                pos = self.pos;
                continue;
            }
            if (c == ch.CH_DOLLAR and pos + 1 < len and src[pos + 1] == ch.CH_LBRACE) {
                pos += 2;
                depth += 1;
                continue;
            }
            if (c == ch.CH_LBRACE and depth > 0) {
                depth += 1;
                pos += 1;
                continue;
            }
            if (c == ch.CH_RBRACE and depth > 0) {
                depth -= 1;
                pos += 1;
                continue;
            }
            pos += 1;
        }
        self.pending_error = error.InvalidContext;
        self.pos = len;
    }

    /// Check if `/` at current pos starts a regex literal (not division).
    pub fn isRegexStart(self: *Scanner) bool {
        if (self.regex_cursor == null) {
            const cursor = self.allocator.create(lexical.RegexCursor) catch return lexical.isRegexStart(self.source, self.pos);
            cursor.* = .{};
            self.regex_cursor = cursor;
        }
        return lexical.isRegexStartWithCursor(self.source, self.pos, self.regex_cursor.?);
    }

    /// Skip a regex literal /.../ including flags.
    pub fn skipRegex(self: *Scanner) void {
        self.pos = lexical.skipRegex(self.source, self.pos);
    }

    /// Skip past a string/comment/template literal if at one. Returns true if skipped.
    pub fn skipNonCode(self: *Scanner) bool {
        if (self.pos >= self.len) return false;
        const c = self.source[self.pos];
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
            self.skipString(c);
            return true;
        }
        if (c == ch.CH_BACKTICK) {
            self.skipTemplateLiteral();
            return true;
        }
        if (c == ch.CH_SLASH and self.pos + 1 < self.len) {
            const next = self.source[self.pos + 1];
            if (next == ch.CH_SLASH) {
                self.pos = @min(ch.lineCommentEnd(self.source, self.pos + 2) + 1, self.len);
                return true;
            }
            if (next == ch.CH_STAR) {
                const end_idx = ch.indexOf(self.source, "*/", self.pos + 2);
                if (end_idx) |e| {
                    self.pos = e + 2;
                } else {
                    self.pending_error = error.InvalidContext;
                    self.pos = self.len;
                }
                return true;
            }
            if (self.isRegexStart()) {
                self.skipRegex();
                return true;
            }
        }
        return false;
    }

    /// Read an identifier at current position
    pub inline fn readIdent(self: *Scanner) []const u8 {
        const start = self.pos;
        while (self.pos < self.len and module_syntax.ident_char_table[self.source[self.pos]]) self.pos += 1;
        return self.source[start..self.pos];
    }

    /// Check if source matches a word at pos (followed by non-ident char).
    /// Uses integer comparison for short words to avoid byte-by-byte loop.
    pub fn matchWord(self: *const Scanner, comptime word: []const u8) bool {
        if (self.pos + word.len > self.len) return false;
        // Boundary check: word must not be followed by an identifier char
        if (self.pos + word.len < self.len and ch.isIdentChar(self.source[self.pos + word.len])) return false;
        // Integer comparison: compare 1-8 bytes as a single integer (comptime-optimized)
        const src_slice = self.source[self.pos..][0..word.len];
        return comptime_match(word.len, src_slice, word);
    }

    /// `module` starts a declaration only when a name or string follows it:
    /// `module.exports = ...` and `module = ...` are expressions.
    pub fn isModuleLikeDeclaration(self: *const Scanner, word_len: usize) bool {
        var p = self.pos + word_len;
        while (p < self.len) : (p += 1) {
            const c = self.source[p];
            if (c == ' ' or c == '\t' or c == '\n' or c == '\r') continue;
            return c != '.' and c != '=';
        }
        return false;
    }

    /// Check if current position is at a top-level statement-starting keyword
    pub fn isTopLevelKeyword(self: *const Scanner) bool {
        if (self.pos >= self.len) return false;
        const c = self.source[self.pos];
        return switch (c) {
            'e' => self.matchWord("export") or self.matchWord("enum"),
            'i' => self.matchWord("import") or self.matchWord("interface"),
            'f' => self.matchWord("function"),
            'c' => self.matchWord("class") or self.matchWord("const"),
            't' => self.matchWord("type"),
            'l' => self.matchWord("let"),
            'v' => self.matchWord("var"),
            'd' => self.matchWord("declare") or self.matchWord("default"),
            'm' => self.matchWord("module"),
            'n' => self.matchWord("namespace"),
            'a' => self.matchWord("abstract") or self.matchWord("async"),
            else => false,
        };
    }

    /// Check for ASI boundary at top level
    pub fn checkASITopLevel(self: *Scanner) bool {
        if (self.pos >= self.len) return false;
        const c = self.source[self.pos];
        if (c != ch.CH_LF and c != ch.CH_CR) return false;
        const saved = self.pos;
        self.pos += 1;
        if (c == ch.CH_CR and self.pos < self.len and self.source[self.pos] == ch.CH_LF) self.pos += 1;
        while (self.pos < self.len) {
            const sc = self.source[self.pos];
            if (sc == ch.CH_SPACE or sc == ch.CH_TAB or sc == ch.CH_CR or sc == ch.CH_LF) {
                self.pos += 1;
                continue;
            }
            if (sc == ch.CH_SLASH and self.pos + 1 < self.len) {
                const next = self.source[self.pos + 1];
                if (next == ch.CH_SLASH) {
                    self.pos = @min(ch.lineCommentEnd(self.source, self.pos + 2) + 1, self.len);
                    continue;
                }
                if (next == ch.CH_STAR) {
                    const end_idx = ch.indexOf(self.source, "*/", self.pos + 2);
                    if (end_idx) |e| {
                        self.pos = e + 2;
                    } else {
                        self.pending_error = error.InvalidContext;
                        self.pos = saved;
                        return true;
                    }
                    continue;
                }
            }
            break;
        }
        const result = self.pos >= self.len or self.isTopLevelKeyword() or self.source[self.pos] == ch.CH_RBRACE or self.source[self.pos] == ch.CH_AT;
        self.pos = saved;
        return result;
    }

    /// An initializer may end before an ordinary identifier statement, not
    /// only a declaration keyword. Look at both operands of the line break.
    /// Canonical tokens keep comment prose and quoted operators out of this
    /// decision. This predicate leaves the scanner position unchanged.
    pub fn checkASIAfterInitializer(self: *Scanner, initializer_start: usize, completed_operand_end: ?usize) module_syntax.SyntaxError!bool {
        if (self.pos >= self.len or self.pos <= initializer_start) return false;
        const current = self.source[self.pos];
        if (current != ch.CH_LF and current != ch.CH_CR and
            !(current == ch.CH_SLASH and self.pos + 1 < self.len and
                (self.source[self.pos + 1] == ch.CH_SLASH or self.source[self.pos + 1] == ch.CH_STAR))) return false;

        var look = self.pos;
        var line_break = false;
        while (look < self.len) {
            const c = self.source[look];
            if (c == ch.CH_SPACE or c == ch.CH_TAB or c == ch.CH_LF or c == ch.CH_CR) {
                line_break = line_break or c == ch.CH_LF or c == ch.CH_CR;
                look += 1;
            } else if (c == ch.CH_SLASH and look + 1 < self.len and self.source[look + 1] == ch.CH_SLASH) {
                look += 2;
                while (look < self.len and self.source[look] != ch.CH_LF and self.source[look] != ch.CH_CR) look += 1;
            } else if (c == ch.CH_SLASH and look + 1 < self.len and self.source[look + 1] == ch.CH_STAR) {
                look += 2;
                while (look < self.len) {
                    if (look + 1 < self.len and self.source[look] == ch.CH_STAR and self.source[look + 1] == ch.CH_SLASH) {
                        look += 2;
                        break;
                    }
                    line_break = line_break or self.source[look] == ch.CH_LF or self.source[look] == ch.CH_CR;
                    look += 1;
                }
            } else break;
        }
        if (!line_break) return false;

        // Check what follows the line break first: if it's a continuation token,
        // we can return false without inspecting the preceding token at all.
        if (look < self.len) {
            // Calls, element access, tags, operators and assertions can continue a
            // complete operand across a line break. A bare identifier cannot.
            if (std.mem.indexOfScalar(u8, ".?:)]},+-*/%<>=&|^`([", self.source[look]) != null) return false;
            const words = [_][]const u8{ "as", "satisfies", "instanceof", "in" };
            for (words) |word| {
                if (look + word.len <= self.len and std.mem.eql(u8, self.source[look .. look + word.len], word) and
                    (look + word.len == self.len or !ch.isIdentChar(self.source[look + word.len]))) return false;
            }
        }

        // Fast path: inspect the last token in initializer_start..self.pos without
        // forcing whole-file tokenization when no comments/slashes interfere.
        if (self.source_tokens == null) {
            var end = self.pos;
            while (end > initializer_start and ch.isWhitespace(self.source[end - 1])) end -= 1;
            if (end == initializer_start) return false;
            const last_ch = self.source[end - 1];
            const line_start = if (std.mem.lastIndexOfScalar(u8, self.source[initializer_start..end], '\n')) |nl|
                initializer_start + nl + 1
            else
                initializer_start;
            const may_have_comment = last_ch == '/' or std.mem.indexOf(u8, self.source[line_start..end], "//") != null;
            if (!may_have_comment) {
                if (completed_operand_end != null and end == completed_operand_end.?) return true;
                if (last_ch == '\'' or last_ch == '"' or last_ch == '`' or last_ch == '}' or last_ch == ']' or last_ch == ')' or (last_ch >= '0' and last_ch <= '9')) return true;
                if (ch.isIdentChar(last_ch)) {
                    var word_start = end - 1;
                    while (word_start > initializer_start and ch.isIdentChar(self.source[word_start - 1])) word_start -= 1;
                    const word = self.source[word_start..end];
                    // Whether `as`/`satisfies`/`of` operate depends on the token
                    // before them, which may sit on an earlier line; the
                    // tokenized path decides.
                    if (!isInfixOnlyWord(word)) return !isPrefixOperatorWord(word);
                } else if (last_ch == '!') {
                    // Postfix non-null assertion (`expr!`) ends an operand; prefix `!` continues.
                    var p = end - 1;
                    while (p > initializer_start and (ch.isWhitespace(self.source[p - 1]) or self.source[p - 1] == '!')) p -= 1;
                    if (p == initializer_start) return false;
                    const prev = self.source[p - 1];
                    if (prev == ')' or prev == ']' or prev == '}' or prev == '\'' or prev == '"' or prev == '`' or (prev >= '0' and prev <= '9')) return true;
                    if (!ch.isIdentChar(prev)) return false;
                    var ws = p - 1;
                    while (ws > initializer_start and ch.isIdentChar(self.source[ws - 1])) ws -= 1;
                    const word = self.source[ws..p];
                    if (!isInfixOnlyWord(word)) return !isPrefixOperatorWord(word);
                } else return std.mem.indexOfScalar(u8, "+-*/%=<>&|^!~?:,.([{", last_ch) == null;
            }
            // Fallback: tokenize only the initializer slice rather than the entire source.
            const slice = self.source[initializer_start..self.pos];
            const slice_items = try module_syntax.tokenizeDeclarationSyntax(self.allocator, slice);
            defer self.allocator.free(slice_items);
            if (slice_items.len == 0) return false;
            const last = slice_items[slice_items.len - 1];
            const last_text = slice[last.start..last.end];
            const complete_operand = completed_operand_end != null and (initializer_start + last.end) == completed_operand_end.?;
            if (!complete_operand and last.kind == .punctuation and last_text.len == 1) {
                if (last_text[0] == '!') return tokenEndsOperand(slice, slice_items, slice_items.len - 1, 0);
                if (std.mem.indexOfScalar(u8, "+-*/%=<>&|^~?:,.([{", last_text[0]) != null) return false;
            }
            if (last.kind == .word and wordContinuesExpression(slice, slice_items, slice_items.len, 0)) return false;
            return true;
        }

        const items = self.source_tokens.?;
        var low: usize = 0;
        var high = items.len;
        while (low < high) {
            const middle = (low + high) / 2;
            if (items[middle].start < self.pos) low = middle + 1 else high = middle;
        }
        if (low == 0 or items[low - 1].start < initializer_start) return false;
        const last = items[low - 1];
        const last_text = self.source[last.start..last.end];
        const complete_operand = completed_operand_end != null and last.end == completed_operand_end.?;
        if (!complete_operand and last.kind == .punctuation and last_text.len == 1) {
            if (last_text[0] == '!') return tokenEndsOperand(self.source, items, low - 1, initializer_start);
            if (std.mem.indexOfScalar(u8, "+-*/%=<>&|^~?:,.([{", last_text[0]) != null) return false;
        }
        if (last.kind == .word and wordContinuesExpression(self.source, items, low, initializer_start)) return false;
        return true;
    }

    fn isPrefixOperatorWord(word: []const u8) bool {
        if (word.len < 2 or word.len > 10) return false;
        return switch (word[0]) {
            'a' => std.mem.eql(u8, word, "as") or std.mem.eql(u8, word, "await"),
            'i' => std.mem.eql(u8, word, "in") or std.mem.eql(u8, word, "instanceof"),
            'o' => std.mem.eql(u8, word, "of"),
            'n' => std.mem.eql(u8, word, "new"),
            't' => std.mem.eql(u8, word, "typeof"),
            'k' => std.mem.eql(u8, word, "keyof"),
            'e' => std.mem.eql(u8, word, "extends"),
            's' => std.mem.eql(u8, word, "satisfies"),
            'r' => std.mem.eql(u8, word, "return"),
            'y' => std.mem.eql(u8, word, "yield"),
            'v' => std.mem.eql(u8, word, "void"),
            else => false,
        };
    }

    /// Contextual keywords that only operate BETWEEN two operands. Anywhere
    /// else - after an operator, a `.`, or at the start of the initializer -
    /// they are ordinary identifiers that end an operand: in `x && as` the `as`
    /// is a variable, so a line ending there is a finished expression, not a
    /// type assertion waiting for its type on the next line.
    fn isInfixOnlyWord(word: []const u8) bool {
        return std.mem.eql(u8, word, "as") or std.mem.eql(u8, word, "satisfies") or std.mem.eql(u8, word, "of");
    }

    /// Does `items[count - 1]` finish an operand?
    fn tokenEndsOperand(source: []const u8, items: []const module_syntax.SyntaxToken, count: usize, min_start: usize) bool {
        if (count == 0) return false;
        const tok = items[count - 1];
        if (tok.start < min_start) return false;
        const text = source[tok.start..tok.end];
        return switch (tok.kind) {
            .quoted, .template => true,
            .word => !wordContinuesExpression(source, items, count, min_start),
            .punctuation => text.len == 1 and switch (text[0]) {
                ')', ']', '}', '0'...'9' => true,
                // A postfix non-null assertion follows an operand; a prefix `!` starts one.
                '!' => tokenEndsOperand(source, items, count - 1, min_start),
                else => false,
            },
        };
    }

    /// Is the word `items[count - 1]` an operator that needs an operand after it?
    fn wordContinuesExpression(source: []const u8, items: []const module_syntax.SyntaxToken, count: usize, min_start: usize) bool {
        const tok = items[count - 1];
        const text = source[tok.start..tok.end];
        if (!isPrefixOperatorWord(text)) return false;
        return !isInfixOnlyWord(text) or tokenEndsOperand(source, items, count - 1, min_start);
    }

    /// Check for ASI boundary in class member context
    pub fn checkASIMember(self: *Scanner) bool {
        if (self.pos >= self.len) return false;
        const c = self.source[self.pos];
        if (c != ch.CH_LF and c != ch.CH_CR) return false;
        const saved = self.pos;
        self.pos += 1;
        if (c == ch.CH_CR and self.pos < self.len and self.source[self.pos] == ch.CH_LF) self.pos += 1;
        while (self.pos < self.len) {
            const sc = self.source[self.pos];
            if (sc == ch.CH_SPACE or sc == ch.CH_TAB or sc == ch.CH_CR or sc == ch.CH_LF) {
                self.pos += 1;
                continue;
            }
            if (sc == ch.CH_SLASH and self.pos + 1 < self.len and self.source[self.pos + 1] == ch.CH_SLASH) {
                self.pos = @min(ch.lineCommentEnd(self.source, self.pos + 2) + 1, self.len);
                continue;
            }
            break;
        }
        if (self.pos >= self.len) {
            self.pos = saved;
            return true;
        }
        const nc = self.source[self.pos];
        // Type continuation operators — NOT end of member
        if (nc == ch.CH_PIPE or nc == ch.CH_AMP or nc == ch.CH_DOT or nc == ch.CH_QUESTION) {
            self.pos = saved;
            return false;
        }
        // Type continuation keywords — first-byte dispatch avoids running 7
        // sequential matchWord calls on every newline at member depth 0.
        const is_type_kw = switch (nc) {
            'e' => self.matchWord("extends"),
            'k' => self.matchWord("keyof"),
            't' => self.matchWord("typeof"),
            'i' => self.matchWord("infer") or self.matchWord("is") or self.matchWord("in"),
            'a' => self.matchWord("as"),
            else => false,
        };
        if (is_type_kw) {
            self.pos = saved;
            return false;
        }
        self.pos = saved;
        return true;
    }

    /// Check if > at current pos is part of => (arrow function)
    pub fn isArrowGT(self: *const Scanner) bool {
        return self.pos > 0 and self.source[self.pos - 1] == ch.CH_EQUAL;
    }

    /// Cached SIMD check for whether the source contains any `__dtsx_` identifier
    /// so synthetic helper name generation avoids repeated whole-file scans.
    pub fn hasDtsxPrefix(self: *Scanner) bool {
        if (self.has_dtsx_prefix) |cached| return cached;
        const found = ch.indexOf(self.source, "__dtsx_", 0) != null;
        self.has_dtsx_prefix = found;
        return found;
    }

    /// Find matching closing bracket, respecting nesting and strings/comments.
    /// Uses 32-byte unrolled SIMD gated by `@reduce(.Or, ...)` to avoid ARM64
    /// NEON `@bitCast` overhead on boring chunks.
    pub fn findMatchingClose(self: *Scanner, open: u8, close: u8) usize {
        var depth: usize = 1;
        const src = self.source;
        const len = self.len;
        var pos = self.pos + 1; // skip opening

        const open_vec: @Vector(16, u8) = @splat(open);
        const close_vec: @Vector(16, u8) = @splat(close);
        const squote_vec: @Vector(16, u8) = @splat(ch.CH_SQUOTE);
        const dquote_vec: @Vector(16, u8) = @splat(ch.CH_DQUOTE);
        const btick_vec: @Vector(16, u8) = @splat(ch.CH_BACKTICK);
        const slash_vec: @Vector(16, u8) = @splat(ch.CH_SLASH);

        while (pos < len) {
            // 16-byte SIMD fast-skip gated by `@reduce(.Or, ...)` so ARM64 NEON
            // skips boring chunks in a single `umaxv` with zero `@bitCast` overhead.
            while (pos + 16 <= len) {
                const chunk: @Vector(16, u8) = src[pos..][0..16].*;
                const interesting = (chunk == open_vec) |
                    (chunk == close_vec) |
                    (chunk == squote_vec) |
                    (chunk == dquote_vec) |
                    (chunk == btick_vec) |
                    (chunk == slash_vec);
                if (@reduce(.Or, interesting)) {
                    const mask: u16 = @bitCast(interesting);
                    pos += @ctz(mask);
                    break;
                }
                pos += 16;
            }
            if (pos >= len) break;

            const c = src[pos];

            // Handle string/comment/template delimiters
            if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
                self.pos = pos;
                self.skipString(c);
                pos = self.pos;
                continue;
            }
            if (c == ch.CH_BACKTICK) {
                self.pos = pos;
                self.skipTemplateLiteral();
                pos = self.pos;
                continue;
            }
            if (c == ch.CH_SLASH and pos + 1 < len) {
                const next = src[pos + 1];
                if (next == ch.CH_SLASH) {
                    pos = @min(ch.lineCommentEnd(src, pos + 2) + 1, len);
                    continue;
                }
                if (next == ch.CH_STAR) {
                    const end_idx = ch.indexOf(src, "*/", pos + 2);
                    if (end_idx) |e| {
                        pos = e + 2;
                    } else {
                        self.pending_error = error.InvalidContext;
                        self.pos = len;
                        return len;
                    }
                    continue;
                }
                self.pos = pos;
                if (self.isRegexStart()) {
                    self.skipRegex();
                    pos = self.pos;
                    continue;
                }
            }

            if (c == open) {
                depth += 1;
            } else if (c == close) {
                // Don't match > that's part of =>
                if (close == ch.CH_RANGLE and pos > 0 and src[pos - 1] == ch.CH_EQUAL) {
                    pos += 1;
                    continue;
                }
                depth -= 1;
                if (depth == 0) {
                    pos += 1;
                    self.pos = pos;
                    return pos;
                }
            }
            pos += 1;
        }
        self.pos = pos;
        return pos;
    }

    /// Skip one runtime statement without consuming a declaration after its block.
    pub fn skipRuntimeStatement(self: *Scanner) bool {
        if (self.pos < self.len and self.source[self.pos] == ch.CH_LBRACE) {
            _ = self.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
            return true;
        }
        const is_if = self.matchWord("if");
        const is_do = self.matchWord("do");
        const is_try = self.matchWord("try");
        const is_for = self.matchWord("for");
        if (!is_if and !is_do and !is_try and !is_for and !self.matchWord("while") and !self.matchWord("switch") and !self.matchWord("with")) return false;
        _ = self.readIdent();
        self.skipWhitespaceAndComments();
        if (is_for and self.matchWord("await")) {
            self.pos += 5;
            self.skipWhitespaceAndComments();
        }
        if (!is_do and !is_try and self.pos < self.len and self.source[self.pos] == ch.CH_LPAREN)
            _ = self.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
        self.skipRuntimeBody();
        self.skipWhitespaceAndComments();
        if (is_if and self.matchWord("else")) {
            self.pos += 4;
            self.skipRuntimeBody();
        } else if (is_do and self.matchWord("while")) {
            self.pos += 5;
            self.skipWhitespaceAndComments();
            if (self.pos < self.len and self.source[self.pos] == ch.CH_LPAREN)
                _ = self.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
            self.skipWhitespaceAndComments();
            if (self.pos < self.len and self.source[self.pos] == ch.CH_SEMI) self.pos += 1;
        } else if (is_try) {
            if (self.matchWord("catch")) {
                self.pos += 5;
                self.skipWhitespaceAndComments();
                if (self.pos < self.len and self.source[self.pos] == ch.CH_LPAREN)
                    _ = self.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
                self.skipRuntimeBody();
                self.skipWhitespaceAndComments();
            }
            if (self.matchWord("finally")) {
                self.pos += 7;
                self.skipRuntimeBody();
            }
        }
        return true;
    }

    fn skipRuntimeBody(self: *Scanner) void {
        self.skipWhitespaceAndComments();
        if (!self.skipRuntimeStatement()) self.skipToStatementEnd();
    }

    /// Skip to statement end (semicolon at depth 0, matching brace, or ASI).
    /// Uses SIMD to skip 16 non-structural bytes at a time.
    pub fn skipToStatementEnd(self: *Scanner) void {
        self.skipToStatementEndOpts(false, true);
    }

    /// Like skipToStatementEnd, for expression contexts (such as `export default <expr>`)
    /// where a leading object literal `{ ... }` may be followed by `as T`, `satisfies T`, etc.
    pub fn skipToExpressionEnd(self: *Scanner) void {
        self.skipToStatementEndOpts(false, false);
    }

    /// Like skipToStatementEnd, but inside a namespace body: an unmatched '}'
    /// closes the namespace rather than this statement, so it is left for the
    /// body loop to consume.
    pub fn skipToStatementEndInBlock(self: *Scanner) void {
        self.skipToStatementEndOpts(true, true);
    }

    inline fn skipToStatementEndOpts(self: *Scanner, stop_before_unmatched_brace: bool, allow_balanced_brace_end: bool) void {
        var brace_depth: isize = 0;
        var paren_depth: isize = 0;
        var bracket_depth: isize = 0;
        var jsx_depth: isize = 0;
        const terminate_on_balanced_brace = allow_balanced_brace_end and self.pos < self.len and self.source[self.pos] == ch.CH_LBRACE;
        while (self.pos < self.len) {
            // SIMD fast-skip: bulk-skip bytes that can't be structural.
            if (brace_depth > 0) {
                // Inside braces: look for { } ' " ` /
                while (self.pos + 16 <= self.len) {
                    const chunk: @Vector(16, u8) = self.source[self.pos..][0..16].*;
                    const interesting = (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LPAREN))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RPAREN))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACKET))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACKET))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LANGLE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SQUOTE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_DQUOTE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SLASH)));
                    if (@reduce(.Or, interesting)) {
                        const mask: u16 = @bitCast(interesting);
                        self.pos += @ctz(mask);
                        break;
                    }
                    self.pos += 16;
                }
            } else {
                // At depth 0: also look for ; \n \r (statement terminators)
                while (self.pos + 16 <= self.len) {
                    const chunk: @Vector(16, u8) = self.source[self.pos..][0..16].*;
                    const interesting = (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LPAREN))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RPAREN))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACKET))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACKET))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LANGLE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SQUOTE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_DQUOTE))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SLASH))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_SEMI))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_LF))) |
                        (chunk == @as(@Vector(16, u8), @splat(ch.CH_CR)));
                    if (@reduce(.Or, interesting)) {
                        const mask: u16 = @bitCast(interesting);
                        self.pos += @ctz(mask);
                        break;
                    }
                    self.pos += 16;
                }
            }
            if (self.pos >= self.len) break;

            const c = self.source[self.pos];

            if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
                self.skipString(c);
                continue;
            }
            if (c == ch.CH_BACKTICK) {
                self.skipTemplateLiteral();
                continue;
            }
            if (c == ch.CH_SLASH) {
                // JSX closing tags are not regex literals. Preserving the scan
                // position here lets ASI terminate at the declaration after the
                // complete element instead of consuming the following export.
                if (self.pos > 0 and self.source[self.pos - 1] == ch.CH_LANGLE) {
                    self.pos += 1;
                    continue;
                }
                if (self.skipNonCode()) continue;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_LANGLE) {
                if (self.readJsxTag(self.pos) catch |err| {
                    self.pending_error = err;
                    self.pos = self.len;
                    return;
                }) |tag| jsx_depth = @max(0, jsx_depth + tag.delta);
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_LBRACE) {
                brace_depth += 1;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_LPAREN) {
                paren_depth += 1;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_RPAREN) {
                if (paren_depth > 0) paren_depth -= 1;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_LBRACKET) {
                bracket_depth += 1;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_RBRACKET) {
                if (bracket_depth > 0) bracket_depth -= 1;
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_RBRACE) {
                const closes_nested_brace = brace_depth > 0;
                if (!closes_nested_brace and stop_before_unmatched_brace and paren_depth == 0 and bracket_depth == 0 and jsx_depth == 0) return;
                if (closes_nested_brace) brace_depth -= 1;
                if ((!closes_nested_brace or terminate_on_balanced_brace) and brace_depth == 0 and paren_depth == 0 and bracket_depth == 0 and jsx_depth == 0) {
                    self.pos += 1;
                    return;
                }
                if (closes_nested_brace and brace_depth == 0 and paren_depth == 0 and bracket_depth == 0 and jsx_depth == 0) {
                    const after_block = self.pos + 1;
                    self.pos = after_block;
                    self.skipWhitespaceAndComments();
                    const starts_declaration = self.isTopLevelKeyword();
                    self.pos = after_block;
                    if (starts_declaration) return;
                    continue;
                }
                self.pos += 1;
                continue;
            }
            if (c == ch.CH_SEMI and brace_depth == 0 and paren_depth == 0 and bracket_depth == 0 and jsx_depth == 0) {
                self.pos += 1;
                return;
            }
            if ((c == ch.CH_LF or c == ch.CH_CR) and brace_depth == 0 and paren_depth == 0 and bracket_depth == 0 and jsx_depth == 0) {
                if (self.checkASITopLevel()) return;
            }
            self.pos += 1;
        }
    }

    /// Return true when `using` at `start_pos` starts an ES2025 `using <ident> ...` binding (no line terminator).
    fn isUsingBindingAt(self: *const Scanner, start_pos: usize) bool {
        var p = start_pos + 5;
        var saw_ws = false;
        while (p < self.len) {
            const c = self.source[p];
            if (c == ch.CH_SPACE or c == ch.CH_TAB) {
                saw_ws = true;
                p += 1;
            } else if (c == ch.CH_SLASH and p + 1 < self.len and self.source[p + 1] == ch.CH_STAR) {
                if (ch.indexOf(self.source, "*/", p + 2)) |end| {
                    if (std.mem.indexOfAny(u8, self.source[p + 2 .. end], "\r\n") != null) return false;
                    saw_ws = true;
                    p = end + 2;
                } else return false;
            } else break;
        }
        return saw_ws and p < self.len and ch.isIdentStart(self.source[p]);
    }

    /// Return true when `using` at `self.pos` starts an ES2025 `using <ident> ...` binding (no line terminator).
    pub fn isUsingBinding(self: *const Scanner) bool {
        return self.isUsingBindingAt(self.pos);
    }

    /// Return true when `await` at `self.pos` is followed on the same line by `using <ident> ...`.
    pub fn isAwaitUsingBinding(self: *const Scanner) bool {
        var p = self.pos + 5;
        var saw_ws = false;
        while (p < self.len) {
            const c = self.source[p];
            if (c == ch.CH_SPACE or c == ch.CH_TAB) {
                saw_ws = true;
                p += 1;
            } else if (c == ch.CH_SLASH and p + 1 < self.len and self.source[p + 1] == ch.CH_STAR) {
                if (ch.indexOf(self.source, "*/", p + 2)) |end| {
                    if (std.mem.indexOfAny(u8, self.source[p + 2 .. end], "\r\n") != null) return false;
                    saw_ws = true;
                    p = end + 2;
                } else return false;
            } else break;
        }
        if (!saw_ws or p + 5 > self.len or !std.mem.eql(u8, self.source[p .. p + 5], "using")) return false;
        if (p + 5 < self.len and ch.isIdentChar(self.source[p + 5])) return false;
        return self.isUsingBindingAt(p);
    }

    /// Skip trailing `with { ... }` or `assert { ... }` import/export attributes.
    pub fn skipImportAttributes(self: *Scanner) []const u8 {
        const saved = self.pos;
        self.skipWhitespaceAndComments();
        if (self.pos < self.len) {
            const attr_start = self.pos;
            const kw_len: usize = if (self.matchWord("with")) 4 else if (self.matchWord("assert")) 6 else 0;
            if (kw_len > 0) {
                self.pos += kw_len;
                self.skipWhitespaceAndComments();
                if (self.pos < self.len and self.source[self.pos] == ch.CH_LBRACE) {
                    _ = self.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
                    return self.sliceTrimmed(attr_start, self.pos);
                }
            }
        }
        self.pos = saved;
        return "";
    }

    /// Skip export braces: { ... } [from '...'] [with { ... }] [;]
    pub fn skipExportBraces(self: *Scanner) void {
        _ = self.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
        while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
        if (self.matchWord("from")) {
            self.pos += 4;
            while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
            if (self.pos < self.len) {
                const qc = self.source[self.pos];
                if (qc == ch.CH_SQUOTE or qc == ch.CH_DQUOTE) {
                    self.skipString(qc);
                    _ = self.skipImportAttributes();
                }
            }
        }
        while (self.pos < self.len and (self.source[self.pos] == ch.CH_SPACE or self.source[self.pos] == ch.CH_TAB)) self.pos += 1;
        if (self.pos < self.len and self.source[self.pos] == ch.CH_SEMI) self.pos += 1;
    }

    /// Skip export star: * [as name] from '...' [with { ... }] [;]
    pub fn skipExportStar(self: *Scanner) void {
        self.pos += 1; // skip *
        while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
        if (self.matchWord("as")) {
            self.pos += 2;
            while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
            if (self.pos < self.len and (self.source[self.pos] == ch.CH_SQUOTE or self.source[self.pos] == ch.CH_DQUOTE)) {
                self.skipString(self.source[self.pos]);
            } else {
                _ = self.readIdent();
            }
            while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
        }
        if (self.matchWord("from")) {
            self.pos += 4;
            while (self.pos < self.len and ch.isWhitespace(self.source[self.pos])) self.pos += 1;
            if (self.pos < self.len) {
                const qc = self.source[self.pos];
                if (qc == ch.CH_SQUOTE or qc == ch.CH_DQUOTE) {
                    self.skipString(qc);
                    _ = self.skipImportAttributes();
                }
            }
        }
        while (self.pos < self.len and (self.source[self.pos] == ch.CH_SPACE or self.source[self.pos] == ch.CH_TAB)) self.pos += 1;
        if (self.pos < self.len and self.source[self.pos] == ch.CH_SEMI) self.pos += 1;
    }

    /// Peek at what char comes after a word (skipping whitespace).
    /// Defensive bounds check on pos+word.len handles the edge where the
    /// caller positions at end-of-source.
    /// First code byte after `word`, skipping whitespace and comments
    /// (`private /* note */ (` is a method named `private`).
    pub fn peekAfterWord(self: *const Scanner, word: []const u8) u8 {
        if (self.pos + word.len > self.len) return 0;
        var p = self.pos + word.len;
        while (p < self.len) {
            const c = self.source[p];
            if (ch.isWhitespace(c)) {
                p += 1;
            } else if (c == '/' and p + 1 < self.len and self.source[p + 1] == '/') {
                p = ch.lineCommentEnd(self.source, p + 2);
            } else if (c == '/' and p + 1 < self.len and self.source[p + 1] == '*') {
                p = if (ch.indexOf(self.source, "*/", p + 2)) |close| close + 2 else self.len;
            } else break;
        }
        return if (p < self.len) self.source[p] else 0;
    }

    /// Peek ahead to check if word2 follows word1
    pub fn peekAfterKeyword(self: *const Scanner, word1: []const u8, word2: []const u8) bool {
        var p = self.pos + word1.len;
        while (p < self.len and ch.isWhitespace(self.source[p])) p += 1;
        // First-byte fast-fail: avoid std.mem.eql call when first char doesn't match.
        if (p >= self.len or word2.len == 0) return false;
        if (self.source[p] != word2[0]) return false;
        if (p + word2.len > self.len) return false;
        if (!std.mem.eql(u8, self.source[p .. p + word2.len], word2)) return false;
        return p + word2.len >= self.len or !ch.isIdentChar(self.source[p + word2.len]);
    }

    /// Extract a brace-enclosed block as text from current position
    pub fn extractBraceBlock(self: *Scanner) []const u8 {
        const block_start = self.pos;
        _ = self.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
        return self.source[block_start..self.pos];
    }

    /// Read a member name (identifier, computed property [expr], or #private)
    pub fn readMemberName(self: *Scanner) []const u8 {
        if (self.pos >= self.len) return "";
        const c = self.source[self.pos];
        if (c == ch.CH_LBRACKET) {
            const start = self.pos;
            _ = self.findMatchingClose(ch.CH_LBRACKET, ch.CH_RBRACKET);
            return self.source[start..self.pos];
        }
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
            const start = self.pos;
            self.skipString(c);
            return self.source[start..self.pos];
        }
        if (c == ch.CH_HASH) {
            // Zero-copy: keep the leading `#` as part of the source slice instead
            // of allocating a new buffer to prepend it.
            const start = self.pos;
            self.pos += 1;
            _ = self.readIdent();
            return self.source[start..self.pos];
        }
        if (c >= '0' and c <= '9') {
            const start = self.pos;
            while (self.pos < self.len) {
                const nc = self.source[self.pos];
                if ((nc >= '0' and nc <= '9') or (nc >= 'a' and nc <= 'f') or (nc >= 'A' and nc <= 'F') or nc == '.' or nc == '_' or nc == 'x' or nc == 'X' or nc == 'o' or nc == 'O' or nc == 'b' or nc == 'B' or nc == 'n') {
                    self.pos += 1;
                } else break;
            }
            return self.source[start..self.pos];
        }
        return self.readIdent();
    }

    /// Skip a class member (to next member boundary)
    pub fn skipClassMember(self: *Scanner) void {
        var depth: isize = 0;
        while (self.pos < self.len) {
            if (self.skipNonCode()) continue;
            const c = self.source[self.pos];
            if (c == ch.CH_LBRACE or c == ch.CH_LPAREN) {
                depth += 1;
            } else if (c == ch.CH_RBRACE or c == ch.CH_RPAREN) {
                if (depth == 0) return;
                depth -= 1;
            } else if (c == ch.CH_SEMI and depth == 0) {
                self.pos += 1;
                return;
            }
            if (depth == 0 and self.checkASIMember()) return;
            self.pos += 1;
        }
    }

    // ========================================================================
    // Public scan entry point
    // ========================================================================

    pub fn setSourceFilename(self: *Scanner, filename: []const u8) void {
        self.jsx_syntax = std.mem.endsWith(u8, filename, ".tsx") or std.mem.endsWith(u8, filename, ".jsx");
    }

    pub fn readJsxTag(self: *Scanner, index: usize) std.mem.Allocator.Error!?lexical.JsxTagInfo {
        if (self.jsx_reader == null) self.jsx_reader = .{ .source = self.source, .allocator = self.allocator };
        return self.jsx_reader.?.read(index);
    }

    pub fn readInitializerType(self: *Scanner, opening: usize, initializer_start: usize, previous_operand_end: ?usize) module_syntax.SyntaxError!?initializer_types.Span {
        if (self.initializer_type_reader == null) self.initializer_type_reader = .{ .source = self.source, .tokens = try self.sourceTokens(), .allocator = self.allocator };
        return self.initializer_type_reader.?.read(opening, initializer_start, previous_operand_end);
    }

    /// Tokens of the whole source, lexed on first use and then reused.
    pub fn sourceTokens(self: *Scanner) module_syntax.SyntaxError![]const module_syntax.SyntaxToken {
        if (self.source_tokens) |tokens| return tokens;
        const tokens = try module_syntax.tokenizeDeclarationSyntax(self.allocator, self.source);
        self.source_tokens = tokens;
        return tokens;
    }

    fn hasFunctionDeclaration(self: *const Scanner) bool {
        if (self.non_exported_function_groups.count() > 0) return true;
        for (self.declarations.items) |d| {
            if (d.kind == .function_decl) return true;
        }
        if (self.non_exported_types_inited) {
            var it = self.non_exported_types.valueIterator();
            while (it.next()) |d| {
                if (d.kind == .function_decl) return true;
            }
        }
        return false;
    }

    /// Scan TypeScript source and extract all declarations
    pub fn scan(self: *Scanner) !ScanResult {
        if (self.len > std.math.maxInt(u32)) return error.InvalidContext;
        // Skip UTF-8 BOM (EF BB BF). Check exact bytes — the previous `>= 0xEF`
        // guard was over-permissive, accepting non-BOM high bytes only to fall
        // through the strict triple-check.
        if (self.len >= 3 and self.source[0] == 0xEF and self.source[1] == 0xBB and self.source[2] == 0xBF) {
            self.pos = 3;
        }

        // Main scan loop — delegate to scan_loop module
        try @import("scan_loop.zig").scanMainLoop(self);
        if (self.pending_error) |err| return err;
        // Any non-exported `declare const/let/var` seen before the file's first
        // import/export belongs to private closure once we know this is a module.
        if (self.external_module and self.has_non_exported_ambient_var) {
            var kept: usize = 0;
            for (self.declarations.items) |d| {
                if (!d.is_exported and d.kind == .variable_decl) {
                    self.putNonExportedType(d.name, d);
                } else {
                    self.declarations.items[kept] = d;
                    kept += 1;
                }
            }
            self.declarations.shrinkRetainingCapacity(kept);
            if (self.pending_error) |err| return err;
        }
        try @import("semantic_context.zig").resolveConstructorFields(self);

        // Discard overload implementations before computing the emitted dependency graph.
        if (self.func_body_indices_inited and self.func_body_indices.count() > 0) {
            removeOverloadImplementations(&self.declarations);
            var groups = self.non_exported_function_groups.valueIterator();
            while (groups.next()) |group| removeOverloadImplementations(group);
        }

        if (self.has_unknown_top_level_stmt and self.hasFunctionDeclaration()) {
            try @import("function_properties.zig").attach(self.allocator, self.source, try self.sourceTokens(), self.declarations.items, &self.non_exported_types, &self.non_exported_function_groups);
        }
        try @import("enum_declarations.zig").attach(self.allocator, self.declarations.items, &self.non_exported_types);
        try @import("computed_keys.zig").attach(self.allocator, self.declarations.items, &self.non_exported_types);
        if (self.isolated_declarations) {
            try value_inference.inferDeclarationCallTypes(self.allocator, self.declarations.items, &self.non_exported_types);
        } else if (value_inference.hasCandidateVar(self.declarations.items, &self.non_exported_types)) {
            var imports = try @import("semantic_context.zig").importedFunctions(self);
            defer imports.deinit();
            try value_inference.inferDeclarationValueAliasesWithImports(self.allocator, self.source, self.source_tokens, self.declarations.items, &self.non_exported_types, &imports);
        } else {
            try value_inference.inferDeclarationCallTypes(self.allocator, self.declarations.items, &self.non_exported_types);
        }

        // Resolve referenced non-exported types from the surviving public signatures.
        if (self.non_exported_types_inited and self.non_exported_types.count() > 0) {
            try resolveReferencedTypes(&self.declarations, &self.non_exported_types, &self.non_exported_function_groups, &self.private_type_groups, self.external_module);
        }

        return .{
            .declarations = self.declarations,
            .non_exported_types = self.non_exported_types,
        };
    }
};

// ========================================================================
// Post-processing helpers (outside Scanner for clarity)
// ========================================================================

/// Check if name appears as a whole word in text (fast indexOf + boundary check)
pub fn isWordInText(name: []const u8, text: []const u8) bool {
    if (name.len == 0 or name.len > text.len) return false;
    var search_from: usize = 0;
    while (search_from < text.len) {
        const idx = ch.indexOf(text, name, search_from) orelse return false;
        const before: u8 = if (idx > 0) text[idx - 1] else ' ';
        const after: u8 = if (idx + name.len < text.len) text[idx + name.len] else ' ';
        const before_ok = !ch.isIdentChar(before);
        const after_ok = !ch.isIdentChar(after);
        if (before_ok and after_ok) return true;
        // When the right boundary fails (we matched a longer identifier), skip past
        // the entire identifier so we don't re-scan its prefix. When only the left
        // boundary fails, advance just by 1 to allow overlapping self-similar names.
        search_from = if (!after_ok) idx + name.len else idx + 1;
    }
    return false;
}

/// Resolve non-exported types that are referenced by exported declarations
fn resolveReferencedTypes(declarations: *std.array_list.Managed(Declaration), non_exported_types: *std.StringHashMap(Declaration), non_exported_function_groups: *const std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)), private_type_groups: ?*const std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)), external_module: bool) !void {
    // Preserve the class candidate when a merged interface or namespace owns
    // the same name. Private classes participate in closure rather than roots.
    var private_classes = std.StringHashMap(Declaration).init(declarations.allocator);
    defer private_classes.deinit();
    if (external_module) {
        var kept: usize = 0;
        for (declarations.items) |declaration| {
            if (declaration.kind == .class_decl and !declaration.is_exported) {
                try private_classes.put(declaration.name, declaration);
                if (!non_exported_types.contains(declaration.name)) try non_exported_types.put(declaration.name, declaration);
            } else {
                if (!declaration.is_exported and (declaration.kind == .type_decl or declaration.kind == .interface_decl)) {
                    if (non_exported_types.get(declaration.name)) |value| {
                        if (value.kind == .variable_decl or value.kind == .function_decl) continue;
                    }
                }
                declarations.items[kept] = declaration;
                kept += 1;
            }
        }
        declarations.shrinkRetainingCapacity(kept);
    }
    const full_filter = CandidateFilter.init(non_exported_types);
    var colliding_types = std.StringHashMap(Declaration).init(declarations.allocator);
    defer colliding_types.deinit();
    if (private_type_groups) |groups| {
        var iterator = groups.iterator();
        while (iterator.next()) |entry| {
            if (non_exported_types.get(entry.key_ptr.*)) |value| {
                if (value.kind == .variable_decl or value.kind == .function_decl) try colliding_types.put(entry.key_ptr.*, entry.value_ptr.items[0]);
            }
        }
    }
    var emitted = std.AutoHashMap(usize, void).init(declarations.allocator);
    defer emitted.deinit();
    if (private_classes.count() > 0 or colliding_types.count() > 0) {
        try emitted.ensureTotalCapacity(@intCast(declarations.items.len));
        for (declarations.items) |declaration| try emitted.put(declaration.start, {});
    }
    var resolved = std.StringHashMap(void).init(declarations.allocator);
    defer resolved.deinit();
    var decl_names = std.StringHashMap(void).init(declarations.allocator);
    defer decl_names.deinit();

    var value_decl_names = std.StringHashMap(void).init(declarations.allocator);
    defer value_decl_names.deinit();
    // Only record declaration names that could collide with a non-exported candidate.
    for (declarations.items) |d| {
        if (full_filter.mayContain(d.name) and non_exported_types.contains(d.name)) {
            try decl_names.put(d.name, {});
            if (d.kind != .type_decl and d.kind != .interface_decl) try value_decl_names.put(d.name, {});
        }
    }

    // Filter out non-exported candidates that are already emitted in `declarations`
    // (unless they participate in private class merging or colliding type groups).
    // On declaration-heavy files this typically eliminates 80-95% of candidates
    // before any text scanning begins.
    var active_candidates = std.StringHashMap(Declaration).init(declarations.allocator);
    defer active_candidates.deinit();
    {
        var it = non_exported_types.iterator();
        while (it.next()) |entry| {
            const name = entry.key_ptr.*;
            const decl_val = entry.value_ptr.*;
            const value_only = decl_val.kind == .function_decl or decl_val.kind == .variable_decl;
            const already_emitted = if (value_only) value_decl_names.contains(name) else decl_names.contains(name);
            if (!already_emitted or private_classes.contains(name) or colliding_types.contains(name)) {
                try active_candidates.put(name, decl_val);
            }
        }
    }
    if (active_candidates.count() == 0 and colliding_types.count() == 0) return;

    const words = CandidateWords.init(&active_candidates);
    const has_colliding = colliding_types.count() > 0;
    const active_count = active_candidates.count();

    var type_references = std.StringHashMap(void).init(declarations.allocator);
    defer type_references.deinit();
    var resolved_types = std.StringHashMap(void).init(declarations.allocator);
    defer resolved_types.deinit();
    const type_capture: ?declaration_refs.TypeReferences = if (has_colliding) .{ .candidates = &colliding_types, .references = &type_references } else null;
    var word_set = std.StringHashMap(void).init(declarations.allocator);
    defer word_set.deinit();
    var value_references = std.StringHashMap(void).init(declarations.allocator);
    defer value_references.deinit();
    var initializer_references = std.StringHashMap(void).init(declarations.allocator);
    defer initializer_references.deinit();
    for (declarations.items) |d| {
        if (!words.filter.has_value_decl and !has_colliding and word_set.count() == active_count) break;
        if (d.value.len > 0 and words.filter.has_non_function) try addInitializerReferences(d.value, words, &initializer_references);
        if (d.kind != .import_decl and try words.collect(d.text, &word_set, &value_references, has_colliding))
            try declaration_refs.collectReferences(declarations.allocator, d, &value_references, type_capture);
    }

    // Move outside loop — reuse across iterations (allocated lazily on first insertion)
    var to_insert = std.array_list.Managed(Declaration).init(declarations.allocator);
    defer to_insert.deinit();

    var all_inserted = std.array_list.Managed(Declaration).init(declarations.allocator);
    defer all_inserted.deinit();

    while (true) {
        to_insert.clearRetainingCapacity();

        var it = active_candidates.iterator();
        while (it.next()) |entry| {
            const name = entry.key_ptr.*;
            if (resolved.contains(name)) continue;

            // O(1) lookup instead of O(n*m) text scanning
            const value_only = entry.value_ptr.kind == .function_decl or entry.value_ptr.kind == .variable_decl;
            const referenced = if (value_only) value_references.contains(name) else word_set.contains(name);
            if (referenced or (entry.value_ptr.kind != .function_decl and initializer_references.contains(name))) {
                if (private_classes.get(name)) |merged_class| {
                    for ([_]Declaration{ merged_class, entry.value_ptr.* }) |member| {
                        const present = try emitted.getOrPut(member.start);
                        if (!present.found_existing) try to_insert.append(member);
                    }
                    try decl_names.put(name, {});
                } else if (!(if (value_only) value_decl_names.contains(name) else decl_names.contains(name))) {
                    const group = if (entry.value_ptr.kind == .function_decl) non_exported_function_groups.get(name) else null;
                    if (group) |members| {
                        try to_insert.appendSlice(members.items);
                    } else {
                        try to_insert.append(entry.value_ptr.*);
                    }
                    try decl_names.put(name, {});
                    if (value_only) try value_decl_names.put(name, {});
                }
                try resolved.put(name, {});
            }
        }

        if (private_type_groups) |groups| {
            var iterator = groups.iterator();
            while (iterator.next()) |entry| {
                const name = entry.key_ptr.*;
                if (!colliding_types.contains(name) or resolved_types.contains(name) or !type_references.contains(name)) continue;
                for (entry.value_ptr.items) |member| {
                    const present = try emitted.getOrPut(member.start);
                    if (!present.found_existing) try to_insert.append(member);
                }
                try resolved_types.put(name, {});
            }
        }

        if (to_insert.items.len == 0) break;

        try all_inserted.appendSlice(to_insert.items);

        // Add new texts to search
        for (to_insert.items) |d| {
            if (d.kind != .import_decl) {
                if (d.value.len > 0 and words.filter.has_non_function) try addInitializerReferences(d.value, words, &initializer_references);
                if (try words.collect(d.text, &word_set, &value_references, has_colliding))
                    try declaration_refs.collectReferences(declarations.allocator, d, &value_references, type_capture);
            }
        }
    }

    if (all_inserted.items.len > 0) {
        // Sort once by start position and merge in-place backward into declarations.
        std.mem.sort(Declaration, all_inserted.items, {}, struct {
            fn cmp(_: void, a: Declaration, b: Declaration) bool {
                return a.start < b.start;
            }
        }.cmp);

        const old_len = declarations.items.len;
        const add_len = all_inserted.items.len;
        try declarations.resize(old_len + add_len);
        var oi: usize = old_len;
        var ai: usize = add_len;
        var wi: usize = old_len + add_len;
        while (ai > 0) {
            wi -= 1;
            if (oi > 0 and declarations.items[oi - 1].start >= all_inserted.items[ai - 1].start) {
                oi -= 1;
                declarations.items[wi] = declarations.items[oi];
            } else {
                ai -= 1;
                declarations.items[wi] = all_inserted.items[ai];
            }
        }
    }
}

const CandidateWords = struct {
    names: *const std.StringHashMap(Declaration),
    filter: CandidateFilter,
    small_count: u8 = 0,
    small_names: [8][]const u8 = undefined,
    small_is_value: [8]bool = @splat(false),

    fn init(names: *const std.StringHashMap(Declaration)) CandidateWords {
        var cw = CandidateWords{
            .names = names,
            .filter = CandidateFilter.init(names),
        };
        const count = names.count();
        if (count >= 1 and count <= 8) {
            var it = names.iterator();
            var idx: u8 = 0;
            while (it.next()) |entry| {
                cw.small_names[idx] = entry.key_ptr.*;
                cw.small_is_value[idx] = entry.value_ptr.kind == .function_decl or entry.value_ptr.kind == .variable_decl;
                idx += 1;
            }
            cw.small_count = idx;
        }
        return cw;
    }

    /// Add each candidate name occurring as an identifier-shaped run of
    /// `text` to `found`. Raw bytes are scanned (strings and comments
    /// included), which can only over-approximate the text's tokens. Returns
    /// whether any found name is a private function or variable.
    fn collect(self: CandidateWords, text: []const u8, found: *std.StringHashMap(void), value_refs: *const std.StringHashMap(void), has_colliding: bool) !bool {
        const count = self.names.count();
        if (count == 0 or text.len < self.filter.min_len) return false;
        if (!self.filter.has_value_decl and !has_colliding and found.count() == count) return false;
        var mentions_value = false;
        // For <= 8 active candidates, per-unfound 2-byte SIMD `isWordInText`
        // scans at 16 bytes/cycle and immediately skips already-found names.
        if (self.small_count > 0) {
            for (0..self.small_count) |si| {
                const name = self.small_names[si];
                const is_value = self.small_is_value[si];
                if (!is_value) {
                    if (found.contains(name)) continue;
                    if (isWordInText(name, text)) {
                        try found.put(name, {});
                    }
                } else {
                    if (!has_colliding and value_refs.contains(name)) continue;
                    if (isWordInText(name, text)) {
                        try found.put(name, {});
                        mentions_value = true;
                    }
                }
            }
            return mentions_value;
        }
        const fb = &self.filter.first_byte_table;
        const ident_tbl = &module_syntax.ident_char_table;
        var i: usize = 0;
        while (i < text.len) {
            const c = text[i];
            if (!ident_tbl[c]) {
                i += 1;
                continue;
            }
            if (!fb[c]) {
                // Skip the entire non-matching identifier in one tight loop
                // instead of re-testing every interior byte.
                i += 1;
                while (i < text.len and ident_tbl[text[i]]) i += 1;
                continue;
            }
            const start = i;
            i += 1;
            while (i < text.len and ident_tbl[text[i]]) i += 1;
            const word = text[start..i];
            if (!self.filter.mayContainLengthAndLast(word)) continue;
            const candidate = self.names.getPtr(word) orelse continue;
            try found.put(word, {});
            if (candidate.kind == .function_decl or candidate.kind == .variable_decl) {
                mentions_value = true;
            } else if (!self.filter.has_value_decl and !has_colliding and found.count() == count) {
                return false;
            }
        }
        return mentions_value;
    }
};

/// Cheap membership prefilter over a fixed set of names: a word can only be in
/// the set when its length, first byte, and last byte all occur among the names.
const CandidateFilter = struct {
    lengths: u64 = 0,
    first_bytes: [4]u64 = .{ 0, 0, 0, 0 },
    last_bytes: [4]u64 = .{ 0, 0, 0, 0 },
    first_byte_table: [256]bool = @splat(false),
    first_chars: [4]u8 = .{ 0, 0, 0, 0 },
    first_char_count: u8 = 0,
    min_len: usize = std.math.maxInt(usize),
    has_non_function: bool = false,
    has_value_decl: bool = false,

    fn init(names: *const std.StringHashMap(Declaration)) CandidateFilter {
        var filter = CandidateFilter{};
        var it = names.iterator();
        while (it.next()) |entry| {
            filter.add(entry.key_ptr.*);
            const kind = entry.value_ptr.kind;
            if (kind != .function_decl) filter.has_non_function = true;
            if (kind == .function_decl or kind == .variable_decl) filter.has_value_decl = true;
        }
        if (filter.min_len == std.math.maxInt(usize)) filter.min_len = 0;
        return filter;
    }

    fn add(self: *CandidateFilter, name: []const u8) void {
        if (name.len == 0) return;
        if (name.len < self.min_len) self.min_len = name.len;
        self.lengths |= lengthBit(name.len);
        const first = name[0];
        if (!self.hasFirstByte(first)) {
            if (self.first_char_count < 4) {
                self.first_chars[self.first_char_count] = first;
            }
            if (self.first_char_count < 5) self.first_char_count += 1;
        }
        self.first_bytes[first >> 6] |= @as(u64, 1) << @intCast(first & 63);
        self.first_byte_table[first] = true;
        const last = name[name.len - 1];
        self.last_bytes[last >> 6] |= @as(u64, 1) << @intCast(last & 63);
    }

    inline fn lengthBit(len: usize) u64 {
        return @as(u64, 1) << @intCast(@min(len, 63));
    }

    inline fn hasFirstByte(self: CandidateFilter, byte: u8) bool {
        return self.first_bytes[byte >> 6] & (@as(u64, 1) << @intCast(byte & 63)) != 0;
    }

    inline fn mayContainLengthAndLast(self: CandidateFilter, word: []const u8) bool {
        if (word.len < self.min_len) return false;
        const last = word[word.len - 1];
        return self.lengths & lengthBit(word.len) != 0 and
            self.last_bytes[last >> 6] & (@as(u64, 1) << @intCast(last & 63)) != 0;
    }

    inline fn mayContain(self: CandidateFilter, word: []const u8) bool {
        if (word.len == 0) return false;
        return self.hasFirstByte(word[0]) and self.mayContainLengthAndLast(word);
    }
};

fn addInitializerReferences(value: []const u8, words: CandidateWords, references: *std.StringHashMap(void)) !void {
    var i: usize = 0;
    while (i < value.len) {
        const c = value[i];
        if (c == '\'' or c == '"' or c == '`') {
            const quote = c;
            i += 1;
            while (i < value.len) : (i += 1) {
                if (value[i] == quote and !ch.isEscaped(value, i)) {
                    i += 1;
                    break;
                }
            }
            continue;
        }
        if (c == '/' and i + 1 < value.len and value[i + 1] == '/') {
            i = ch.lineCommentEnd(value, i + 2);
            continue;
        }
        if (c == '/' and i + 1 < value.len and value[i + 1] == '*') {
            i = if (ch.indexOf(value, "*/", i + 2)) |end| end + 2 else value.len;
            continue;
        }
        if (!ch.isIdentStart(c)) {
            i += 1;
            continue;
        }
        const start = i;
        i += 1;
        while (i < value.len and ch.isIdentChar(value[i])) i += 1;
        const word = value[start..i];
        if (!words.filter.mayContain(word) or !words.names.contains(word)) continue;
        var before = start;
        while (before > 0 and ch.isWhitespace(value[before - 1])) before -= 1;
        var after = i;
        while (after < value.len and ch.isWhitespace(value[after])) after += 1;
        const previous = if (before > 0) value[before - 1] else @as(u8, 0);
        const next = if (after < value.len) value[after] else @as(u8, 0);
        const is_spread = start >= 3 and std.mem.eql(u8, value[start - 3 .. start], "...");
        if (next == ':' or (previous == '.' and !is_spread)) continue;
        if (next == '(' and (previous == '{' or previous == ',')) continue;
        try references.put(word, {});
    }
}

/// Remove implementation signatures of overloaded functions
/// Remove implementation signatures of overloaded functions.
/// Single-HashMap approach: count function names, then find and remove body-bearing
/// implementations in one backward pass.
fn removeOverloadImplementations(declarations: *std.array_list.Managed(Declaration)) void {
    // Single HashMap: count function declarations by name. Track overloads inline
    // so we don't need a second iteration pass to count them.
    var func_counts = std.StringHashMap(usize).init(declarations.allocator);
    defer func_counts.deinit();
    var overload_count: usize = 0;

    for (declarations.items) |d| {
        if (d.kind == .function_decl) {
            const entry = func_counts.getOrPut(d.name) catch continue;
            if (!entry.found_existing) {
                entry.value_ptr.* = 1;
            } else {
                entry.value_ptr.* += 1;
                if (entry.value_ptr.* == 2) overload_count += 1;
            }
        }
    }
    if (overload_count == 0) return;

    // Single backward pass: for each overloaded name (count > 1),
    // find and mark the last body-bearing declaration for removal.
    // Use a bitset (array of bools) instead of a HashMap for to_remove.
    const len = declarations.items.len;
    const remove_flags = declarations.allocator.alloc(bool, len) catch return;
    defer declarations.allocator.free(remove_flags);
    @memset(remove_flags, false);

    var found_count: usize = 0;

    // Walk backward: for each overloaded function, mark its last body-bearing impl
    var names_found = std.StringHashMap(void).init(declarations.allocator);
    defer names_found.deinit();

    var i: usize = len;
    while (i > 0) {
        i -= 1;
        const d = declarations.items[i];
        if (d.kind != .function_decl) continue;

        // Check if this function is overloaded
        const count_entry = func_counts.get(d.name) orelse continue;
        if (count_entry <= 1) continue;

        // Already found the impl for this name?
        if (names_found.contains(d.name)) continue;

        // Is this the implementation (has body)?
        if (d.has_body) {
            remove_flags[i] = true;
            found_count += 1;
            names_found.put(d.name, {}) catch {};
            if (found_count == overload_count) break; // All found
        }
    }

    if (found_count == 0) return;

    // Filter in single pass
    var write: usize = 0;
    for (declarations.items, 0..) |d, fi| {
        if (!remove_flags[fi]) {
            declarations.items[write] = d;
            write += 1;
        }
    }
    declarations.shrinkRetainingCapacity(write);
}

// Tests
test "isWordInText" {
    try std.testing.expect(isWordInText("Foo", "extends Foo {"));
    try std.testing.expect(!isWordInText("Foo", "extends FooBar {"));
    try std.testing.expect(isWordInText("Bar", "type: Bar;"));
    try std.testing.expect(!isWordInText("Bar", "type: BarBaz;"));
}

test "scanner skipString" {
    var s = Scanner.init(std.testing.allocator, "'hello world' rest", true, false);
    defer s.deinit();
    s.skipString(ch.CH_SQUOTE);
    try std.testing.expectEqual(@as(usize, 13), s.pos);
}

test "scanner matchWord" {
    var s = Scanner.init(std.testing.allocator, "export const x", true, false);
    defer s.deinit();
    try std.testing.expect(s.matchWord("export"));
    try std.testing.expect(!s.matchWord("expo"));
}

test "scanner skipWhitespaceAndComments" {
    var s = Scanner.init(std.testing.allocator, "  // comment\n  hello", true, false);
    defer s.deinit();
    s.skipWhitespaceAndComments();
    try std.testing.expectEqualStrings("hello", s.source[s.pos .. s.pos + 5]);
}

test "scanner does not classify arbitrary control bytes as whitespace" {
    var s = Scanner.init(std.testing.allocator, "\x00export", true, false);
    defer s.deinit();
    s.skipWhitespaceAndComments();
    try std.testing.expectEqual(@as(usize, 0), s.pos);
}

test "scanner template literals balance nested interpolation braces" {
    const source = "`value: ${{ nested: { answer: 42 } }.nested.answer}` rest";
    var s = Scanner.init(std.testing.allocator, source, true, false);
    defer s.deinit();
    s.skipTemplateLiteral();
    try std.testing.expectEqualStrings(" rest", source[s.pos..]);

    const quoted = "`name:${import('./options').Name}` rest";
    var s2 = Scanner.init(std.testing.allocator, quoted, true, false);
    defer s2.deinit();
    s2.skipTemplateLiteral();
    try std.testing.expectEqual(@as(?anyerror, null), s2.pending_error);
    try std.testing.expectEqualStrings(" rest", quoted[s2.pos..]);
}

test "scanner statement skipping does not treat JSX closing tags as regex" {
    const source = "({ value }) => (<div>{value}</div>)\nexport const next = 1";
    var s = Scanner.init(std.testing.allocator, source, true, true);
    defer s.deinit();
    s.skipToStatementEnd();
    try std.testing.expectEqual(std.mem.indexOfScalar(u8, source, '\n').?, s.pos);

    const unwrapped = "({ value }) => <div>{value}</div>\nexport const next = 1";
    var unwrapped_scanner = Scanner.init(std.testing.allocator, unwrapped, true, true);
    defer unwrapped_scanner.deinit();
    unwrapped_scanner.skipToStatementEnd();
    try std.testing.expectEqual(std.mem.indexOfScalar(u8, unwrapped, '\n').?, unwrapped_scanner.pos);

    const punctuation = "({ value }) => <div>{value}; ready</div>\nexport const next = 1";
    var punctuation_scanner = Scanner.init(std.testing.allocator, punctuation, true, true);
    defer punctuation_scanner.deinit();
    punctuation_scanner.skipToStatementEnd();
    try std.testing.expectEqual(std.mem.indexOfScalar(u8, punctuation, '\n').?, punctuation_scanner.pos);
}

test "scanner keeps exports after nested JSX callback attributes" {
    const source =
        \\export const Results = () => (
        \\  <List render={item => item.score > 0 ? <strong>{item.label}</strong> : <em>none</em>} />
        \\)
        \\export const resultCount = 2
    ;
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var s = Scanner.init(arena.allocator(), source, true, false);
    defer s.deinit();
    _ = try s.scan();
    try std.testing.expect(s.declarations.items.len > 0);
    try std.testing.expectEqualStrings("Results", s.declarations.items[0].name);
    try std.testing.expectEqualStrings(
        "() => (\n  <List render={item => item.score > 0 ? <strong>{item.label}</strong> : <em>none</em>} />\n)",
        s.declarations.items[0].value,
    );
    try std.testing.expectEqual(@as(usize, 2), s.declarations.items.len);
    try std.testing.expectEqualStrings("resultCount", s.declarations.items[1].name);
}

// --- Tests added for performance/fix patches ---

// isWordInText: when a hit fails the right-boundary check (e.g. searching for
// "Foo" inside "FooBar"), the new implementation skips past the matched
// substring instead of advancing one byte. These cases verify both the
// short-circuit and the normal advancement paths still report correctly.
test "isWordInText skips past failing right boundary" {
    // Multiple longer-ident matches followed by a real match — the optimization
    // must not skip the legitimate later match.
    try std.testing.expect(isWordInText("Foo", "FooBar FooBaz Foo;"));
    try std.testing.expect(!isWordInText("Foo", "FooBar FooBaz FooQuux"));
    // Left-boundary failure at an early position (`xxaa`) must advance by 1
    // and still find a real later match (`aa`) — exercises the advance-by-1
    // branch. (Without the trailing standalone `aa`, this string contains
    // no whole-word match: the only "aa" is glued to `xx`.)
    try std.testing.expect(isWordInText("aa", "xxaa aa"));
    // Empty needle is rejected.
    try std.testing.expect(!isWordInText("", "anything"));
    // Needle longer than text is rejected without indexOf.
    try std.testing.expect(!isWordInText("longer", "no"));
}

// peekAfterKeyword: the first-byte fast-fail must short-circuit cleanly when
// the next ident byte after `word1` doesn't even match `word2[0]`.
test "peekAfterKeyword first-byte fast-fail" {
    var s1 = Scanner.init(std.testing.allocator, "async function foo", true, false);
    defer s1.deinit();
    try std.testing.expect(s1.peekAfterKeyword("async", "function"));

    var s2 = Scanner.init(std.testing.allocator, "async const foo", true, false);
    defer s2.deinit();
    try std.testing.expect(!s2.peekAfterKeyword("async", "function"));

    // Empty word2 must be rejected (avoids matching anything spuriously).
    var s3 = Scanner.init(std.testing.allocator, "async ", true, false);
    defer s3.deinit();
    try std.testing.expect(!s3.peekAfterKeyword("async", ""));
}

// isRegexStart: the first-char dispatch must still recognize every keyword
// previously checked, and must reject identifiers that share a prefix with
// one of the regex-introducing keywords.
test "isRegexStart keyword dispatch covers all branches" {
    // Helper: position the scanner at the slash and ask isRegexStart.
    const cases = [_]struct { src: []const u8, expected: bool }{
        .{ .src = "return /a/", .expected = true },
        .{ .src = "typeof /a/", .expected = true },
        .{ .src = "throw /a/", .expected = true },
        .{ .src = "void /a/", .expected = true },
        .{ .src = "delete /a/", .expected = true },
        .{ .src = "new /a/", .expected = true },
        .{ .src = "in /a/", .expected = true },
        .{ .src = "instanceof /a/", .expected = true },
        .{ .src = "of /a/", .expected = true },
        .{ .src = "case /a/", .expected = true },
        .{ .src = "yield /a/", .expected = true },
        .{ .src = "await /a/", .expected = true },
        // Look-alike identifiers must NOT trigger regex-mode.
        .{ .src = "myReturn /a/", .expected = false }, // "myReturn" is not "return"
        .{ .src = "thrower /a/", .expected = false },
        .{ .src = "x /a/", .expected = false }, // 1-char ident, length-bucket reject
    };
    for (cases) |c| {
        var s = Scanner.init(std.testing.allocator, c.src, true, false);
        defer s.deinit();
        // Walk to the slash position
        const slash_idx = std.mem.indexOfScalar(u8, c.src, '/').?;
        s.pos = slash_idx;
        try std.testing.expectEqual(c.expected, s.isRegexStart());
    }
}

fn checkPrivateValueClosureAllocations(allocator: Allocator) !void {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const owned = arena.allocator();
    var declarations = std.array_list.Managed(Declaration).init(owned);
    defer declarations.deinit();
    try declarations.append(.{ .kind = .interface_decl, .name = "Public", .text = "export interface Public { type: string; member: number; [brand]: typeof direct }", .is_exported = true });
    try declarations.append(.{ .kind = .variable_decl, .name = "selected", .text = "export declare const selected: typeof alias;", .is_exported = true });
    var candidates = std.StringHashMap(Declaration).init(owned);
    defer candidates.deinit();
    const private = [_]Declaration{
        .{ .kind = .variable_decl, .name = "type", .text = "declare const type: string;", .value = "'unused'" },
        .{ .kind = .variable_decl, .name = "member", .text = "declare const member: number;", .value = "7" },
        .{ .kind = .variable_decl, .name = "brand", .text = "declare const brand: unique symbol;" },
        .{ .kind = .variable_decl, .name = "direct", .text = "declare const direct: number;", .value = "7" },
        .{ .kind = .variable_decl, .name = "alias", .text = "declare const alias: unknown;", .value = "origin" },
        .{ .kind = .variable_decl, .name = "origin", .text = "declare const origin: Shape;", .value = "new Shape()" },
        .{ .kind = .class_decl, .name = "Shape", .text = "declare class Shape { value: number; }" },
    };
    for (private) |entry| try candidates.put(entry.name, entry);
    var groups: std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)) = .empty;
    defer groups.deinit(owned);
    try resolveReferencedTypes(&declarations, &candidates, &groups, null, false);
    try std.testing.expectEqual(@as(usize, 7), declarations.items.len);
    for (declarations.items) |entry| {
        try std.testing.expect(!std.mem.eql(u8, entry.name, "type"));
        try std.testing.expect(!std.mem.eql(u8, entry.name, "member"));
    }
    for ([_][]const u8{ "brand", "direct", "alias", "origin", "Shape" }) |name| {
        var found = false;
        for (declarations.items) |entry| if (std.mem.eql(u8, entry.name, name)) {
            found = true;
            break;
        };
        try std.testing.expect(found);
    }
}

test "private values use value references while retaining real initializer dependencies" {
    try checkPrivateValueClosureAllocations(std.testing.allocator);
}

test "private value closure propagates backing allocation failures" {
    try std.testing.checkAllAllocationFailures(std.testing.allocator, checkPrivateValueClosureAllocations, .{});
}
