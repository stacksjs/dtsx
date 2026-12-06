/// Declaration extractors - extract specific declaration types from the scanner.
/// Port of scanner.ts high-level extraction functions (lines 590-2598).
const std = @import("std");
const ch = @import("char_utils.zig");
const types = @import("types.zig");
const type_inf = @import("type_inference.zig");
const module_specifiers = @import("module_specifiers.zig");
const binding_patterns = @import("binding_patterns.zig");
const parameter_order = @import("parameters.zig");
const scanner = @import("scanner.zig");
const lexical = @import("lexical.zig");
const Scanner = scanner.Scanner;
const Declaration = types.Declaration;
const DeclarationKind = types.DeclarationKind;
const Allocator = std.mem.Allocator;

// ========================================================================
// Comment extraction
// ========================================================================

fn isTripleSlashDirective(line: []const u8) bool {
    if (line.len < 4 or line[0] != '/' or line[1] != '/' or line[2] != '/') return false;
    const rest = std.mem.trimStart(u8, line[3..], " \t");
    return ch.startsWith(rest, "<reference ") or ch.startsWith(rest, "<reference\t") or ch.startsWith(rest, "<amd-");
}

/// Reverse SIMD scan for `/*` in `source[0..end]`. Replaces scalar `std.mem.lastIndexOf`.
fn lastIndexOfBlockCommentOpen(source: []const u8, end: usize) ?usize {
    if (end < 2) return null;
    const slash_vec: @Vector(16, u8) = @splat('/');
    var pos: usize = end - 1; // rightmost index where `/` can sit with `*` at pos + 1 <= end
    // Check tail before aligned 16-byte reverse loop
    while (pos >= 16) {
        const block_start = pos - 16;
        const chunk: @Vector(16, u8) = source[block_start..][0..16].*;
        const match_mask = chunk == slash_vec;
        if (@reduce(.Or, match_mask)) {
            var bits: u16 = @bitCast(match_mask);
            while (bits != 0) {
                const highest_bit: usize = 15 - @clz(bits);
                const idx = block_start + highest_bit;
                if (source[idx + 1] == '*') return idx;
                bits &= ~(@as(u16, 1) << @intCast(highest_bit));
            }
        }
        pos = block_start;
    }
    while (pos > 0) {
        pos -= 1;
        if (source[pos] == '/' and source[pos + 1] == '*') return pos;
    }
    return null;
}

/// Extract leading JSDoc/block/single-line comments before position
pub fn extractLeadingComments(s: *Scanner, decl_start: usize) ?[]const []const u8 {
    if (!s.keep_comments or decl_start == 0) return null;
    if (decl_start == s.last_trivia_end and !s.last_trivia_had_comment) return null;

    var p: isize = @as(isize, @intCast(decl_start)) - 1;
    while (p >= 0 and ch.isWhitespace(s.source[@intCast(p)])) p -= 1;
    if (p < 0) return null;

    // Fast-fail before touching any buffer: check if there's even a comment before decl_start.
    {
        const pu0: usize = @intCast(p);
        const is_block_end = p >= 1 and s.source[pu0] == ch.CH_SLASH and s.source[pu0 - 1] == ch.CH_STAR;
        if (!is_block_end) {
            var ls0: usize = pu0;
            while (ls0 > 0 and s.source[ls0 - 1] != ch.CH_LF) ls0 -= 1;
            while (ls0 <= pu0 and (s.source[ls0] == ' ' or s.source[ls0] == '\t' or s.source[ls0] == '\r')) ls0 += 1;
            if (ls0 + 1 > pu0 or s.source[ls0] != '/' or s.source[ls0 + 1] != '/') return null;
        }
    }

    var inline_comments: [8][]const u8 = undefined;
    var inline_len: usize = 0;
    var overflow: ?std.array_list.Managed([]const u8) = null;
    var has_block_comment = false;

    while (p >= 0) {
        const pu: usize = @intCast(p);
        // Check for block comment ending with */
        if (p >= 1 and s.source[pu] == ch.CH_SLASH and s.source[pu - 1] == ch.CH_STAR) {
            // Find matching `/*` opener via reverse SIMD scan.
            const search_end = pu - 1;
            const found = lastIndexOfBlockCommentOpen(s.source, search_end);
            if (found) |su| {
                const slice = s.source[su .. pu + 1];
                if (overflow) |*ov| {
                    ov.append(slice) catch {};
                } else if (inline_len < inline_comments.len) {
                    inline_comments[inline_len] = slice;
                    inline_len += 1;
                } else {
                    var ov = std.array_list.Managed([]const u8).init(s.allocator);
                    ov.appendSlice(&inline_comments) catch {};
                    ov.append(slice) catch {};
                    overflow = ov;
                }
                has_block_comment = true;
                p = @as(isize, @intCast(su)) - 1;
                while (p >= 0 and ch.isWhitespace(s.source[@intCast(p)])) p -= 1;
                continue;
            }
            break;
        }

        // Check for single-line comments
        var line_start: usize = pu;
        while (line_start > 0 and s.source[line_start - 1] != ch.CH_LF) line_start -= 1;
        const line_text = ch.sliceTrimmed(s.source, line_start, pu + 1);

        if (line_text.len >= 2 and line_text[0] == '/' and line_text[1] == '/') {
            if (has_block_comment or isTripleSlashDirective(line_text)) break;

            var single_inline: [8][]const u8 = undefined;
            var single_len: usize = 1;
            single_inline[0] = line_text;
            var single_overflow: ?std.array_list.Managed([]const u8) = null;
            p = @as(isize, @intCast(line_start)) - 1;
            while (p >= 0 and (s.source[@intCast(p)] == ch.CH_LF or s.source[@intCast(p)] == ch.CH_CR)) p -= 1;

            while (p >= 0) {
                var ls: usize = @intCast(p);
                while (ls > 0 and s.source[ls - 1] != ch.CH_LF) ls -= 1;
                const lt = ch.sliceTrimmed(s.source, ls, @as(usize, @intCast(p)) + 1);
                if (lt.len >= 2 and lt[0] == '/' and lt[1] == '/') {
                    if (isTripleSlashDirective(lt)) break;
                    if (single_overflow) |*so| {
                        so.append(lt) catch {};
                    } else if (single_len < single_inline.len) {
                        single_inline[single_len] = lt;
                        single_len += 1;
                    } else {
                        var so = std.array_list.Managed([]const u8).init(s.allocator);
                        so.appendSlice(&single_inline) catch {};
                        so.append(lt) catch {};
                        single_overflow = so;
                    }
                    p = @as(isize, @intCast(ls)) - 1;
                    while (p >= 0 and (s.source[@intCast(p)] == ch.CH_LF or s.source[@intCast(p)] == ch.CH_CR)) p -= 1;
                } else if (lt.len == 0) {
                    p = @as(isize, @intCast(ls)) - 1;
                    while (p >= 0 and (s.source[@intCast(p)] == ch.CH_LF or s.source[@intCast(p)] == ch.CH_CR)) p -= 1;
                } else {
                    break;
                }
            }

            const lines_slice: []const []const u8 = if (single_overflow) |*so| so.items else single_inline[0..single_len];
            const entry_text: []const u8 = if (lines_slice.len == 1) lines_slice[0] else blk: {
                var total_len: usize = lines_slice.len - 1;
                for (lines_slice) |line| total_len += line.len;
                const joined = s.allocator.alloc(u8, total_len) catch break;
                var offset: usize = 0;
                var li: usize = lines_slice.len;
                while (li > 0) {
                    li -= 1;
                    const line = lines_slice[li];
                    @memcpy(joined[offset .. offset + line.len], line);
                    offset += line.len;
                    if (li > 0) {
                        joined[offset] = '\n';
                        offset += 1;
                    }
                }
                break :blk joined;
            };
            if (overflow) |*ov| {
                ov.append(entry_text) catch {};
            } else if (inline_len < inline_comments.len) {
                inline_comments[inline_len] = entry_text;
                inline_len += 1;
            } else {
                var ov = std.array_list.Managed([]const u8).init(s.allocator);
                ov.appendSlice(&inline_comments) catch {};
                ov.append(entry_text) catch {};
                overflow = ov;
            }
            continue;
        }
        break;
    }

    if (overflow) |*ov| {
        if (ov.items.len == 0) return null;
        std.mem.reverse([]const u8, ov.items);
        return ov.toOwnedSlice() catch null;
    }
    if (inline_len == 0) return null;
    const out = s.allocator.alloc([]const u8, inline_len) catch return null;
    for (0..inline_len) |idx| {
        out[idx] = inline_comments[inline_len - 1 - idx];
    }
    return out;
}

// ========================================================================
// Import extraction
// ========================================================================

/// Extract import statement text from current position
pub fn extractImport(s: *Scanner, start: usize) Declaration {
    const stmt_start = start;
    var found_quote = false;
    var binding_braces: usize = 0;
    var import_equals: ?module_specifiers.ImportEquals = null;
    var import_attributes: []const u8 = "";
    var spec_quote_start: usize = 0;
    var spec_quote_end: usize = 0;
    while (s.pos < s.len) {
        const c = s.source[s.pos];
        if (c == ch.CH_SLASH and s.pos + 1 < s.len and (s.source[s.pos + 1] == ch.CH_SLASH or s.source[s.pos + 1] == ch.CH_STAR)) {
            s.skipWhitespaceAndComments();
            continue;
        }
        if (c == ch.CH_SEMI) {
            s.pos += 1;
            break;
        }
        if (c == ch.CH_LBRACE) binding_braces += 1 else if (c == ch.CH_RBRACE and binding_braces > 0) binding_braces -= 1;
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
            const q_start = s.pos;
            s.skipString(c);
            if (binding_braces > 0) continue;
            found_quote = true;
            spec_quote_start = q_start;
            spec_quote_end = s.pos;
            const quote_end = s.pos;
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_RPAREN) {
                const close_end = s.pos + 1;
                import_equals = module_specifiers.parseImportEquals(s.allocator, s.source[stmt_start..close_end]) catch |err| {
                    s.pending_error = err;
                    return .{ .kind = .unknown_decl };
                };
                if (import_equals != null) s.pos = close_end else s.pos = quote_end;
            } else {
                s.pos = quote_end;
                import_attributes = s.skipImportAttributes();
            }
            while (s.pos < s.len and (s.source[s.pos] == ch.CH_SPACE or s.source[s.pos] == ch.CH_TAB)) s.pos += 1;
            if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
            break;
        }
        if (c == ch.CH_LF and found_quote) break;
        s.pos += 1;
    }

    const text = s.sliceTrimmed(stmt_start, s.pos);
    // Zero-tokenization fast path for clean single- or multi-line imports (no comments or escapes).
    const simple_import = import_equals == null and found_quote and spec_quote_end > spec_quote_start + 1 and
        ch.indexOf(text, "//", 0) == null and ch.indexOf(text, "/*", 0) == null and
        ch.indexOfChar(text, '\\', 0) == null;

    var syntax: []const u8 = text;
    var clause_end: ?usize = null;
    if (simple_import) {
        // Locate `from` immediately before the module specifier quote in `text`.
        const rel_q_start = spec_quote_start - stmt_start;
        var before_q = rel_q_start;
        while (before_q > 0 and ch.isWhitespace(text[before_q - 1])) before_q -= 1;
        if (before_q >= 4 and std.mem.eql(u8, text[before_q - 4 .. before_q], "from") and
            (before_q == 4 or !module_specifiers.ident_char_table[text[before_q - 5]]))
        {
            clause_end = before_q - 4;
        }
    } else {
        syntax = module_specifiers.normalizeImportSyntax(s.allocator, text) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
        clause_end = module_specifiers.importClauseEnd(s.allocator, syntax) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
    }
    // Check for 'import type ...' (allowing any ASCII whitespace or brace/star after `type`)
    const is_type_only = if (import_equals) |binding| binding.is_type_only else if (clause_end) |end| blk: {
        const clause = ch.sliceTrimmed(syntax, 0, end);
        if (!ch.startsWith(clause, "import") or clause.len <= 6 or (!ch.isWhitespace(clause[6]) and clause[6] != '{' and clause[6] != '*')) break :blk false;
        const after_imp = ch.sliceTrimmed(clause, 6, clause.len);
        if (!ch.startsWith(after_imp, "type") or after_imp.len <= 4 or (!ch.isWhitespace(after_imp[4]) and after_imp[4] != '{' and after_imp[4] != '*')) break :blk false;
        const after_type = ch.sliceTrimmed(after_imp, 4, after_imp.len);
        break :blk after_type.len > 0 and after_type[0] != ',';
    } else false;

    // Detect side-effect imports
    var is_side_effect = false;
    {
        var si: usize = 6; // skip 'import'
        while (si < syntax.len and ch.isWhitespace(syntax[si])) si += 1;
        if (si < syntax.len and syntax[si] == 't' and si + 4 <= syntax.len and std.mem.eql(u8, syntax[si .. si + 4], "type")) {
            si += 4;
            while (si < syntax.len and ch.isWhitespace(syntax[si])) si += 1;
        }
        if (si < syntax.len) {
            const qc = syntax[si];
            is_side_effect = qc == ch.CH_SQUOTE or qc == ch.CH_DQUOTE;
        }
    }

    // Decode the grammatical module literal; trivia is never part of its name.
    var module_src: []const u8 = "";
    if (import_equals) |binding| {
        module_src = binding.source;
    } else if (simple_import) {
        module_src = s.source[spec_quote_start + 1 .. spec_quote_end - 1];
    } else if (module_specifiers.importSourceLiteral(s.allocator, text) catch |err| {
        s.pending_error = err;
        return .{ .kind = .unknown_decl };
    }) |literal| {
        module_src = module_specifiers.decodeStringLiteral(s.allocator, literal) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
    }

    const comments = extractLeadingComments(s, stmt_start);

    // Parse import clause once (cached in Declaration to avoid re-parsing in emitter)
    var parsed_import: ?types.ParsedImport = null;
    if (import_equals) |binding| {
        const resolved_items: [][]const u8 = s.allocator.alloc([]const u8, 1) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
        if (resolved_items.len > 0) resolved_items[0] = binding.name;
        parsed_import = .{
            .default_name = binding.name,
            .source = binding.source,
            .is_type_only = binding.is_type_only,
            .is_import_equals = true,
            .resolved_items = resolved_items,
        };
    }
    if (!is_side_effect and parsed_import == null) pi: {
        const from_idx = clause_end orelse break :pi;
        var import_part = ch.sliceTrimmed(syntax, 0, from_idx);

        // Strip 'import' and optional 'type' / 'defer' (allowing any ASCII whitespace)
        if (ch.startsWith(import_part, "import") and import_part.len > 6 and
            (ch.isWhitespace(import_part[6]) or import_part[6] == '{' or import_part[6] == '*'))
        {
            import_part = ch.sliceTrimmed(import_part, 6, import_part.len);
        }
        if (is_type_only and ch.startsWith(import_part, "type") and import_part.len > 4 and
            (ch.isWhitespace(import_part[4]) or import_part[4] == '{' or import_part[4] == '*'))
        {
            import_part = ch.sliceTrimmed(import_part, 4, import_part.len);
        }
        if (!is_type_only and ch.startsWith(import_part, "defer") and import_part.len > 5 and ch.isWhitespace(import_part[5])) {
            const after_defer = ch.sliceTrimmed(import_part, 5, import_part.len);
            if (after_defer.len > 0 and after_defer[0] == '*') import_part = after_defer;
        }

        const est_items = @max(import_part.len / 24, 8);
        var default_name: ?[]const u8 = null;
        var named_items = std.array_list.Managed([]const u8).init(s.allocator);
        named_items.ensureTotalCapacity(est_items) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };

        // Also collect "resolved" items (with type/as stripped) for filtering
        var resolved_items = std.array_list.Managed([]const u8).init(s.allocator);
        resolved_items.ensureTotalCapacity(est_items) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
        var named_locals = std.array_list.Managed([]const u8).init(s.allocator);
        named_locals.ensureTotalCapacity(est_items) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };

        var is_namespace = false;
        var namespace_name: ?[]const u8 = null;

        const brace_start = ch.indexOfChar(import_part, '{', 0);
        const brace_end = std.mem.lastIndexOf(u8, import_part, "}");

        // Check for namespace import: `* as Name` (with any ASCII whitespace)
        if (if (brace_start == null) ch.indexOfChar(import_part, '*', 0) else null) |star_idx| {
            const after_star = ch.sliceTrimmed(import_part, star_idx + 1, import_part.len);
            if (after_star.len > 2 and after_star[0] == 'a' and after_star[1] == 's' and after_star[2] <= 32) {
                is_namespace = true;
                const ns_name = ch.sliceTrimmed(after_star, 2, after_star.len);
                if (ns_name.len > 0) {
                    namespace_name = ns_name;
                    resolved_items.append(ns_name) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                }
                var before = ch.sliceTrimmed(import_part, 0, star_idx);
                if (before.len > 0 and before[before.len - 1] == ',') before = ch.sliceTrimmed(before, 0, before.len - 1);
                if (before.len > 0) {
                    default_name = before;
                    resolved_items.append(before) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                }
            }
        }

        if (brace_start != null and brace_end != null) {
            const bs = brace_start.?;
            const be = brace_end.?;

            // Default import before braces
            if (bs > 0) {
                var before = ch.sliceTrimmed(import_part, 0, bs);
                if (before.len > 0 and before[before.len - 1] == ',') {
                    before = ch.sliceTrimmed(before, 0, before.len - 1);
                }
                if (before.len > 0 and !ch.contains(before, "*")) {
                    default_name = before;
                    resolved_items.append(before) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                }
            }

            // Named imports — fast scalar comma split when simple_import has no quoted string names.
            const named_part = import_part[bs + 1 .. be];
            const simple_named = simple_import and ch.indexOfChar(named_part, '\'', 0) == null and ch.indexOfChar(named_part, '"', 0) == null;
            if (simple_named) {
                var split_it = std.mem.splitScalar(u8, named_part, ',');
                while (split_it.next()) |raw_item| {
                    const trimmed = ch.sliceTrimmed(raw_item, 0, raw_item.len);
                    if (trimmed.len == 0) continue;
                    // Normalize internal multi-space/tab/newline runs only when present
                    // (single identifiers like `Foo` take zero allocations).
                    var needs_norm = false;
                    var prev_ws = false;
                    for (trimmed) |bc| {
                        if (bc == '\t' or bc == '\n' or bc == '\r' or (bc == ' ' and prev_ws)) {
                            needs_norm = true;
                            break;
                        }
                        prev_ws = (bc == ' ');
                    }
                    const display_item: []const u8 = if (needs_norm) blk: {
                        const buf = s.allocator.alloc(u8, trimmed.len) catch |err| {
                            s.pending_error = err;
                            return .{ .kind = .unknown_decl };
                        };
                        var wp: usize = 0;
                        var in_ws = false;
                        for (trimmed) |bc| {
                            if (bc <= 32) {
                                if (!in_ws) {
                                    buf[wp] = ' ';
                                    wp += 1;
                                    in_ws = true;
                                }
                            } else {
                                buf[wp] = bc;
                                wp += 1;
                                in_ws = false;
                            }
                        }
                        break :blk buf[0..wp];
                    } else trimmed;
                    named_items.append(display_item) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                    var resolved = display_item;
                    if (resolved.len > 5 and ch.startsWith(resolved, "type ") and !ch.startsWith(resolved[5..], "as ")) {
                        resolved = resolved[5..];
                    }
                    if (std.mem.lastIndexOf(u8, resolved, " as ")) |as_idx| {
                        resolved = resolved[as_idx + 4 ..];
                    }
                    named_locals.append(resolved) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                    if (resolved.len > 0) resolved_items.append(resolved) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                }
            } else {
                const items = module_specifiers.splitImportItems(s.allocator, named_part) catch |err| {
                    s.pending_error = err;
                    return .{ .kind = .unknown_decl };
                };
                for (items) |raw_item| {
                    const trimmed = ch.sliceTrimmed(raw_item, 0, raw_item.len);
                    if (trimmed.len == 0) continue;
                    named_items.append(trimmed) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };

                    // Resolve: strip 'type ' prefix, use alias after ' as '
                    var resolved = trimmed;
                    if (module_specifiers.isTypeOnlyImportItem(s.allocator, resolved) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    }) {
                        resolved = ch.sliceTrimmed(resolved, 5, resolved.len);
                    }
                    if (std.mem.lastIndexOf(u8, resolved, " as ")) |as_idx| {
                        resolved = ch.sliceTrimmed(resolved, as_idx + 4, resolved.len);
                    }
                    named_locals.append(resolved) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                    if (resolved.len > 0) resolved_items.append(resolved) catch |err| {
                        s.pending_error = err;
                        return .{ .kind = .unknown_decl };
                    };
                }
            }
        } else if (!is_namespace) {
            // Default import only
            if (import_part.len > 0 and !ch.contains(import_part, "*")) {
                default_name = import_part;
                resolved_items.append(import_part) catch |err| {
                    s.pending_error = err;
                    return .{ .kind = .unknown_decl };
                };
            }
        }

        // toOwnedSlice trims unused capacity — important for non-arena callers.
        parsed_import = .{
            .default_name = default_name,
            .named_items = named_items.toOwnedSlice() catch |err| {
                s.pending_error = err;
                return .{ .kind = .unknown_decl };
            },
            .source = module_src,
            .is_type_only = is_type_only,
            .is_namespace = is_namespace,
            .namespace_name = namespace_name,
            .resolved_items = resolved_items.toOwnedSlice() catch |err| {
                s.pending_error = err;
                return .{ .kind = .unknown_decl };
            },
            .named_locals = named_locals.toOwnedSlice() catch |err| {
                s.pending_error = err;
                return .{ .kind = .unknown_decl };
            },
            .attributes = import_attributes,
        };
    }

    const parsed_import_ptr: ?*const types.ParsedImport = if (parsed_import) |pi| blk: {
        const ptr = s.allocator.create(types.ParsedImport) catch |err| {
            s.pending_error = err;
            return .{ .kind = .unknown_decl };
        };
        ptr.* = pi;
        break :blk ptr;
    } else null;

    return .{
        .kind = .import_decl,
        .name = "",
        .text = text,
        .is_exported = false,
        .is_type_only = is_type_only,
        .is_side_effect = is_side_effect,
        .source_module = module_src,
        .leading_comments = comments,
        .start = stmt_start,
        .end = s.pos,
        .parsed_import = parsed_import_ptr,
    };
}

// ========================================================================
// Generics, params, return type extraction
// ========================================================================

/// Extract type parameters <...> (normalized to single line)
pub fn extractGenerics(s: *Scanner) []const u8 {
    if (s.pos >= s.len or s.source[s.pos] != ch.CH_LANGLE) return "";
    const start = s.pos;
    _ = s.findMatchingClose(ch.CH_LANGLE, ch.CH_RANGLE);
    const raw = s.source[start..s.pos];
    // Normalize multi-line generics to single line. indexOfChar is the
    // single-byte SIMD path; the previous code used the multi-byte indexOf.
    if (ch.indexOfChar(raw, '\n', 0) != null) {
        // Direct alloc: output ≤ input length (whitespace/comments collapsed)
        const buf = s.allocator.alloc(u8, raw.len) catch return raw;
        var pos: usize = 0;
        var prev_space = false;
        var i: usize = 0;
        while (i < raw.len) {
            const c = raw[i];
            if (c == '\'' or c == '"' or c == '`') {
                const str_end = quotedValueEnd(raw, i, c);
                const slice = raw[i..str_end];
                @memcpy(buf[pos..][0..slice.len], slice);
                pos += slice.len;
                prev_space = false;
                i = str_end;
                continue;
            }
            if (c == '/' and i + 1 < raw.len and raw[i + 1] == '/') {
                i = ch.indexOfChar(raw, '\n', i + 2) orelse raw.len;
                continue;
            }
            if (c == '/' and i + 1 < raw.len and raw[i + 1] == '*') {
                i = if (ch.indexOf(raw, "*/", i + 2)) |close| close + 2 else raw.len;
                continue;
            }
            if (c == ' ' or c == '\t' or c == '\n' or c == '\r') {
                if (!prev_space and pos > 0 and buf[pos - 1] != '<') {
                    buf[pos] = ' ';
                    pos += 1;
                    prev_space = true;
                }
                i += 1;
            } else {
                if (c == '>' and prev_space and pos > 0 and buf[pos - 1] == ' ') {
                    pos -= 1;
                }
                buf[pos] = c;
                pos += 1;
                prev_space = false;
                i += 1;
            }
        }
        return buf[0..pos];
    }
    return raw;
}

/// Extract parameter list (...) as raw text
pub fn extractParamList(s: *Scanner) []const u8 {
    if (s.pos >= s.len or s.source[s.pos] != ch.CH_LPAREN) return "()";
    const start = s.pos;
    _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
    return s.source[start..s.pos];
}

const return_type_special_table: [256]bool = blk: {
    var table: [256]bool = @splat(false);
    for ("'\"`/()[]<>{};\n\r") |byte| table[byte] = true;
    break :blk table;
};

/// 16-byte SIMD scan to the next delimiter/quote/comment/newline byte in type syntax.
inline fn skipToTypeSpecial(src: []const u8, start: usize) usize {
    var pos = start;
    const len = src.len;
    while (pos + 16 <= len) {
        const chunk: @Vector(16, u8) = src[pos..][0..16].*;
        const interesting =
            (chunk == @as(@Vector(16, u8), @splat('\''))) |
            (chunk == @as(@Vector(16, u8), @splat('"'))) |
            (chunk == @as(@Vector(16, u8), @splat('`'))) |
            (chunk == @as(@Vector(16, u8), @splat('/'))) |
            (chunk == @as(@Vector(16, u8), @splat('('))) |
            (chunk == @as(@Vector(16, u8), @splat(')'))) |
            (chunk == @as(@Vector(16, u8), @splat('['))) |
            (chunk == @as(@Vector(16, u8), @splat(']'))) |
            (chunk == @as(@Vector(16, u8), @splat('<'))) |
            (chunk == @as(@Vector(16, u8), @splat('>'))) |
            (chunk == @as(@Vector(16, u8), @splat('{'))) |
            (chunk == @as(@Vector(16, u8), @splat('}'))) |
            (chunk == @as(@Vector(16, u8), @splat(';'))) |
            (chunk == @as(@Vector(16, u8), @splat('\n'))) |
            (chunk == @as(@Vector(16, u8), @splat('\r')));
        if (@reduce(.Or, interesting)) {
            const mask: u16 = @bitCast(interesting);
            return pos + @ctz(mask);
        }
        pos += 16;
    }
    while (pos < len and !return_type_special_table[src[pos]]) pos += 1;
    return pos;
}

/// Extract return type annotation `: ReturnType` after params
pub fn extractReturnType(s: *Scanner) []const u8 {
    s.skipWhitespaceAndComments();
    if (s.pos < s.len and s.source[s.pos] == ch.CH_COLON) {
        s.pos += 1; // skip :
        s.skipWhitespaceAndComments();
        const src = s.source;
        const len = s.len;
        const start = s.pos;
        var pos = start;
        var depth: isize = 0;
        var last_type_token_end = start;
        while (pos < len) {
            if (!return_type_special_table[src[pos]]) {
                const next_pos = skipToTypeSpecial(src, pos);
                var code_end = next_pos;
                while (code_end > pos and (src[code_end - 1] == ' ' or src[code_end - 1] == '\t')) code_end -= 1;
                if (code_end > pos) last_type_token_end = code_end;
                pos = next_pos;
                continue;
            }
            const c = src[pos];
            switch (c) {
                '\'', '"', '`', '/' => {
                    s.pos = pos;
                    if (s.skipNonCode()) {
                        pos = s.pos;
                        // Literal types are significant; comments between tokens are trivia.
                        if (c != ch.CH_SLASH) last_type_token_end = pos;
                        continue;
                    }
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                '(', '[', '<' => {
                    depth += 1;
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                ')', ']' => {
                    depth -= 1;
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                '>' => {
                    if (!(pos > 0 and src[pos - 1] == ch.CH_EQUAL)) depth -= 1;
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                '{' => {
                    if (depth > 0) {
                        depth += 1;
                    } else if (expectsReturnTypeOperand(ch.sliceTrimmed(src, start, last_type_token_end))) {
                        depth += 1;
                    } else {
                        break; // function body
                    }
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                '}' => {
                    if (depth == 0) break;
                    depth -= 1;
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                ';' => {
                    if (depth == 0) break;
                    last_type_token_end = pos + 1;
                    pos += 1;
                },
                '\n', '\r' => {
                    if (depth == 0) {
                        s.pos = pos;
                        if (s.checkASIMember() and !expectsReturnTypeOperand(ch.sliceTrimmed(src, start, last_type_token_end))) break;
                    }
                    pos += 1;
                },
                else => unreachable,
            }
        }
        s.pos = pos;
        return ch.sliceTrimmed(src, start, pos);
    }
    return "";
}

/// A brace or newline after these tokens still belongs to the return type.
fn expectsReturnTypeOperand(prefix: []const u8) bool {
    if (prefix.len == 0) return true;
    return switch (prefix[prefix.len - 1]) {
        '|', '&', '?', ':' => true,
        '>' => prefix.len >= 2 and prefix[prefix.len - 2] == '=',
        's' => endsWithWord(prefix, "is") or endsWithWord(prefix, "extends"),
        'f' => endsWithWord(prefix, "keyof"),
        'y' => endsWithWord(prefix, "readonly"),
        else => false,
    };
}

fn endsWithWord(text: []const u8, word: []const u8) bool {
    if (text.len < word.len) return false;
    const idx = text.len - word.len;
    if (!std.mem.eql(u8, text[idx..], word)) return false;
    return idx == 0 or !ch.isIdentChar(text[idx - 1]);
}

// ========================================================================
// Parameter processing
// ========================================================================

/// Check if string is a numeric literal: decimal, scientific, radix-prefixed,
/// with numeric separators (the shared inference grammar).
pub fn isNumericLiteral(v: []const u8) bool {
    return type_inf.isNumericLiteral(v);
}

fn isBigIntLiteral(v: []const u8) bool {
    return type_inf.isBigIntLiteral(v);
}

/// Infer type from a default value expression (simple cases)
pub fn inferTypeFromDefault(s: *Scanner, value: []const u8) []const u8 {
    const v = std.mem.trim(u8, value, " \t\r\n");
    if (v.len == 0) return "unknown";
    if (type_inf.stripTrailingAsConst(v) != null and !type_inf.isFunctionExpression(v)) {
        return type_inf.inferNarrowType(s.allocator, v, true, false, 0) catch |err| {
            s.pending_error = err;
            return "unknown";
        };
    }
    // Dispatch simple literals BEFORE semantic_context.expressionType so literal
    // defaults never pay for directCall / token scanning.
    const simple: []const u8 = switch (v[0]) {
        't' => if (std.mem.eql(u8, v, "true")) "boolean" else "unknown",
        'f' => if (std.mem.eql(u8, v, "false")) "boolean" else "unknown",
        '[' => if (v.len >= 2 and v[v.len - 1] == ']' and type_inf.findMatchingBracket(v, 0, '[', ']') == v.len - 1) "unknown[]" else "unknown",
        '{' => if (v.len >= 2 and v[v.len - 1] == '}' and type_inf.findMatchingBracket(v, 0, '{', '}') == v.len - 1) "Record<string, unknown>" else "unknown",
        '\'', '"' => if (isSingleStringLiteral(v)) "string" else "unknown",
        '`' => if (isPlainTemplateLiteral(v)) "string" else "unknown",
        '-', '.', '0'...'9' => if (isNumericLiteral(v)) "number" else if (isBigIntLiteral(v)) "bigint" else "unknown",
        '/' => if (type_inf.isRegexLiteral(v)) "RegExp" else "unknown",
        else => "unknown",
    };
    if (!std.mem.eql(u8, simple, "unknown")) return simple;
    if (ch.startsWith(v, "new ")) {
        return type_inf.inferNewExpressionType(s.allocator, v, null) catch |err| {
            s.pending_error = err;
            return "unknown";
        };
    }
    if (@import("semantic_context.zig").expressionType(s, v) catch |err| {
        s.pending_error = err;
        return "unknown";
    }) |known| return known;
    if (type_inf.isFunctionExpression(v)) {
        return type_inf.inferFunctionType(s.allocator, v, false, 0, false) catch |err| {
            s.pending_error = err;
            return "unknown";
        };
    }
    return type_inf.inferCallType(s.allocator, v) catch |err| {
        s.pending_error = err;
        return "unknown";
    } orelse "unknown";
}

/// Infer literal type from initializer value (for const-like / static readonly)
/// Literal type of an initializer, mirroring the TypeScript emitter: `as const`
/// is stripped, string concatenations fold to a literal (or widen to string),
/// numeric arithmetic widens to number, and calls fall back to ReturnType.
pub fn inferLiteralType(alloc: std.mem.Allocator, value: []const u8) []const u8 {
    var v = std.mem.trim(u8, value, " \t\r\n");
    if (type_inf.stripTrailingAsConst(v)) |stripped| v = stripped;
    if (std.mem.eql(u8, v, "true") or std.mem.eql(u8, v, "false")) return v;
    if (v.len > 0 and (isNumericLiteral(v) or isBigIntLiteral(v))) return type_inf.numericLiteralType(alloc, v) catch v;
    // A substitution-free template is its own literal type (`a` is valid type syntax).
    if (isPlainTemplateLiteral(v)) return v;
    if (literalExpressionType(alloc, v)) |expression_type| return expression_type;
    return (type_inf.inferCallType(alloc, v) catch null) orelse "unknown";
}

fn quotedValueEnd(value: []const u8, start: usize, quote: u8) usize {
    var index = start + 1;
    while (index < value.len) {
        const c = value[index];
        if (c == '\\') {
            index += 2;
            continue;
        }
        index += 1;
        if (c == quote) break;
    }
    return @min(index, value.len);
}

fn isSingleStringLiteral(value: []const u8) bool {
    return value.len >= 2 and (value[0] == '\'' or value[0] == '"') and quotedValueEnd(value, 0, value[0]) == value.len;
}

/// Classify an expression that starts with a string literal: exactly one
/// literal, a concatenation of literals (evaluated to the joined literal), or
/// a `+` with at least one string operand (`string`). Null otherwise.
pub fn classifyStringExpression(alloc: std.mem.Allocator, v: []const u8) ?[]const u8 {
    if (isSingleStringLiteral(v)) return v;
    const classified = literalExpressionType(alloc, v) orelse return null;
    return if (std.mem.eql(u8, classified, "number")) null else classified;
}

fn literalExpressionType(alloc: std.mem.Allocator, v: []const u8) ?[]const u8 {
    if (v.len == 0) return null;
    if (isSingleStringLiteral(v)) return v;
    // Top-level `+` parts (strings, templates and comments are opaque).
    var parts = std.array_list.Managed([]const u8).init(alloc);
    var depth: i32 = 0;
    var start: usize = 0;
    var i: usize = 0;
    while (i < v.len) {
        const c = v[i];
        if (c == '\'' or c == '"' or c == '`') {
            i = quotedValueEnd(v, i, c);
            continue;
        }
        if (c == '/' and i + 1 < v.len and (v[i + 1] == '/' or v[i + 1] == '*')) {
            if (v[i + 1] == '/') {
                i = std.mem.indexOfScalarPos(u8, v, i + 2, '\n') orelse v.len;
            } else {
                i = if (std.mem.indexOfPos(u8, v, i + 2, "*/")) |close| close + 2 else v.len;
            }
            continue;
        }
        if (c == '(' or c == '[' or c == '{') depth += 1 else if (c == ')' or c == ']' or c == '}') depth -= 1;
        if (c == '+' and depth == 0) {
            parts.append(v[start..i]) catch return null;
            start = i + 1;
        }
        i += 1;
    }
    parts.append(v[start..]) catch return null;
    if (parts.items.len > 1) {
        var has_string = false;
        var all_strings = true;
        var joined = std.array_list.Managed(u8).init(alloc);
        for (parts.items) |raw_part| {
            const part = std.mem.trim(u8, raw_part, " \t\r\n");
            if (isSingleStringLiteral(part)) {
                has_string = true;
                // Decode the literal body: \n \t \r \0 and identity escapes.
                var j: usize = 1;
                while (j + 1 < part.len) : (j += 1) {
                    if (part[j] == '\\' and j + 2 < part.len) {
                        j += 1;
                        const decoded: u8 = switch (part[j]) {
                            'n' => '\n',
                            't' => '\t',
                            'r' => '\r',
                            '0' => 0,
                            else => part[j],
                        };
                        joined.append(decoded) catch return null;
                    } else joined.append(part[j]) catch return null;
                }
            } else all_strings = false;
        }
        if (all_strings) {
            var quoted = std.array_list.Managed(u8).init(alloc);
            quoted.append('\'') catch return null;
            for (joined.items) |c| {
                const escaped: []const u8 = switch (c) {
                    '\\' => "\\\\",
                    '\'' => "\\'",
                    '\n' => "\\n",
                    '\r' => "\\r",
                    '\t' => "\\t",
                    else => &.{c},
                };
                quoted.appendSlice(escaped) catch return null;
            }
            quoted.append('\'') catch return null;
            return quoted.items;
        }
        return if (has_string) "string" else null;
    }
    // Purely numeric arithmetic (`60 * 1000`, `(1 / 2) * 60`) widens to number.
    var has_digit = false;
    var has_operator = false;
    for (v) |c| {
        switch (c) {
            '0'...'9' => has_digit = true,
            '+', '*', '/', '%', '-', ' ', '\t', '\n', '\r' => has_operator = true,
            '(', ')', '.' => {},
            else => return null,
        }
    }
    return if (has_digit and has_operator) "number" else null;
}

/// An expression without the comments that follow its last token.
pub fn withoutTrailingComments(text: []const u8) []const u8 {
    if (ch.indexOf(text, "//", 0) == null and ch.indexOf(text, "/*", 0) == null) return text;
    var code_end: usize = 0;
    var i: usize = 0;
    while (i < text.len) {
        const c = text[i];
        if (c == '\'' or c == '"' or c == '`') {
            i = quotedValueEnd(text, i, c);
            code_end = i;
            continue;
        }
        if (c == '\\') {
            i = @min(i + 2, text.len);
            code_end = i;
            continue;
        }
        if (c == '/' and i + 1 < text.len and text[i + 1] == '/') {
            i = ch.lineCommentEnd(text, i + 2);
            continue;
        }
        if (c == '/' and i + 1 < text.len and text[i + 1] == '*') {
            i = if (ch.indexOf(text, "*/", i + 2)) |close| close + 2 else text.len;
            continue;
        }
        i += 1;
        if (c > 32) code_end = i;
    }
    return if (code_end < text.len) std.mem.trimEnd(u8, text[0..code_end], " \t\r\n") else text;
}

test "withoutTrailingComments keeps literals and drops trailing comments" {
    try std.testing.expectEqualStrings("1", withoutTrailingComments("1 // note"));
    try std.testing.expectEqualStrings("'http://example.com'", withoutTrailingComments("'http://example.com' // site"));
    try std.testing.expectEqualStrings("[1, 2]", withoutTrailingComments("[1, 2] /* x */ // y"));
    try std.testing.expectEqualStrings("a /* inner */ + b", withoutTrailingComments("a /* inner */ + b"));
    try std.testing.expectEqualStrings("1", withoutTrailingComments("1 // note\r"));
}

/// Extract type from `as Type` assertion in initializer
pub fn extractAssertion(init_text: []const u8) ?[]const u8 {
    if (type_inf.stripTrailingAsConst(init_text) != null) return null;
    // Cheap pre-check: if `as` doesn't appear anywhere, skip the entire walk.
    if (ch.indexOf(init_text, "as", 0) == null) return null;

    // The last ` as ` outside brackets, braces, parentheses, strings, comments,
    // and regex literals, guarded against lower-precedence operators before `as`.
    var last_as: ?usize = null;
    var depth: isize = 0;
    var i: usize = 0;
    while (i < init_text.len) : (i += 1) {
        const c = init_text[i];
        if (c == '\'' or c == '"' or c == '`') {
            i = quotedValueEnd(init_text, i, c) - 1;
            continue;
        }
        if (c == '/' and i + 1 < init_text.len and init_text[i + 1] == '/') {
            while (i < init_text.len and init_text[i] != '\n') i += 1;
            continue;
        }
        if (c == '/' and i + 1 < init_text.len and init_text[i + 1] == '*') {
            i = if (std.mem.indexOfPos(u8, init_text, i + 2, "*/")) |close| close + 1 else init_text.len;
            continue;
        }
        if (c == '/') {
            var previous: isize = @as(isize, @intCast(i)) - 1;
            while (previous >= 0 and init_text[@intCast(previous)] <= 32) previous -= 1;
            if (previous < 0 or std.mem.indexOfScalar(u8, "([{:;,=!?&|+*-~>", init_text[@intCast(previous)]) != null) {
                var in_class = false;
                i += 1;
                while (i < init_text.len) : (i += 1) {
                    const r = init_text[i];
                    if (r == '\\') {
                        i += 1;
                    } else if (r == '[') {
                        in_class = true;
                    } else if (r == ']') {
                        in_class = false;
                    } else if (r == '/' and !in_class) break;
                }
                continue;
            }
        }
        if (c == '(' or c == '[' or c == '{') {
            depth += 1;
        } else if (c == ')' or c == ']' or c == '}') {
            depth -= 1;
        } else if (depth == 0) {
            if (last_as == null) {
                const next: u8 = if (i + 1 < init_text.len) init_text[i + 1] else 0;
                if (c == '=' and next == '>') return null;
                if (c == '?' and next != '.') return null;
                if (c == ':' or c == ',' or c == '|' or c == '&' or c == '^') return null;
                if ((c == '=' or c == '!') and next == '=') return null;
            }
            if (ch.isWhitespace(c) and i + 4 <= init_text.len and
                init_text[i + 1] == 'a' and init_text[i + 2] == 's' and ch.isWhitespace(init_text[i + 3]))
            {
                last_as = i;
            }
        }
    }
    if (last_as) |idx| {
        var after = std.mem.trim(u8, init_text[idx + 4 ..], " \t\r\n");
        if (after.len > 0 and after[after.len - 1] == ';') after = std.mem.trim(u8, after[0 .. after.len - 1], " \t\r\n");
        if (after.len > 0 and !std.mem.eql(u8, after, "const") and type_inf.isValidTopLevelTypeTail(after)) return after;
    }
    return null;
}

/// Look ahead from `<` inside a parameter default value to distinguish a
/// generic type argument list (`new Map<string, number>()`) from a comparison
/// or shift operator (`a < b`). Returns the matching `>` index when followed
/// by `(` or `` ` ``, or `null` otherwise.
fn findDefaultGenericClose(text: []const u8, start: usize) ?usize {
    var prev: isize = @as(isize, @intCast(start)) - 1;
    while (prev >= 0 and text[@intCast(prev)] <= 32) prev -= 1;
    if (prev < 0) return null;
    const pc = text[@intCast(prev)];
    if (!ch.isIdentChar(pc) and pc != ch.CH_RBRACKET and pc != ch.CH_RPAREN) return null;
    var angle: usize = 1;
    var paren: usize = 0;
    var bracket: usize = 0;
    var brace: usize = 0;
    var j: usize = start + 1;
    while (j < text.len) : (j += 1) {
        const c = text[j];
        if (c == '\'' or c == '"' or c == '`') {
            j = quotedValueEnd(text, j, c) - 1;
            continue;
        }
        if (c == ch.CH_LPAREN) {
            paren += 1;
        } else if (c == ch.CH_RPAREN) {
            if (paren == 0) return null;
            paren -= 1;
        } else if (c == ch.CH_LBRACKET) {
            bracket += 1;
        } else if (c == ch.CH_RBRACKET) {
            if (bracket == 0) return null;
            bracket -= 1;
        } else if (c == ch.CH_LBRACE) {
            brace += 1;
        } else if (c == ch.CH_RBRACE) {
            if (brace == 0) return null;
            brace -= 1;
        } else if (paren == 0 and bracket == 0 and brace == 0) {
            if (c == ch.CH_SEMI) return null;
            if (c == ch.CH_EQUAL and (j + 1 >= text.len or text[j + 1] != ch.CH_RANGLE)) return null;
            if (c == ch.CH_LANGLE) {
                angle += 1;
            } else if (c == ch.CH_RANGLE and (j == 0 or text[j - 1] != ch.CH_EQUAL)) {
                angle -= 1;
                if (angle == 0) {
                    var after = j + 1;
                    while (after < text.len and text[after] <= 32) after += 1;
                    if (after < text.len and (text[after] == ch.CH_LPAREN or text[after] == ch.CH_BACKTICK)) {
                        return j;
                    }
                    return null;
                }
            }
        }
    }
    return null;
}

/// Build DTS-safe parameter text from raw parameter text
/// A parameter's text without its comments. The splitters keep a JSDoc block
/// that precedes a parameter as part of it, and everything downstream reads the
/// text positionally: a commented `public readonly body?: string` was dropped as
/// a property and written into the constructor signature with its modifiers and
/// prose, a declaration file TypeScript cannot parse.
fn stripParamComments(s: *Scanner, text: []const u8) []const u8 {
    if (ch.indexOfChar(text, '/', 0) == null) return text;
    const out = s.allocator.alloc(u8, text.len) catch |err| {
        s.pending_error = err;
        return text;
    };
    var n: usize = 0;
    var in_str = false;
    var str_ch: u8 = 0;
    var i: usize = 0;
    while (i < text.len) : (i += 1) {
        const c = text[i];
        if (in_str) {
            out[n] = c;
            n += 1;
            if (c == ch.CH_BACKSLASH and i + 1 < text.len) {
                i += 1;
                out[n] = text[i];
                n += 1;
                continue;
            }
            if (c == str_ch) in_str = false;
            continue;
        }
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE or c == ch.CH_BACKTICK) {
            in_str = true;
            str_ch = c;
            out[n] = c;
            n += 1;
            continue;
        }
        if (c == '/' and i + 1 < text.len) {
            if (text[i + 1] == '*') {
                if (ch.indexOf(text, "*/", i + 2)) |end| {
                    i = end + 1;
                } else {
                    i = text.len;
                }
                out[n] = ' ';
                n += 1;
                continue;
            }
            if (text[i + 1] == '/') {
                while (i + 1 < text.len and text[i + 1] != '\n') i += 1;
                continue;
            }
            if (lexical.isRegexStart(text, i)) {
                const end = lexical.skipRegex(text, i);
                @memcpy(out[n..][0 .. end - i], text[i..end]);
                n += end - i;
                i = end - 1;
                continue;
            }
        }
        out[n] = c;
        n += 1;
    }
    return std.mem.trim(u8, out[0..n], " \t\r\n");
}

/// Whether a parameter has an initializer at depth 0 (`x: T = d`, not `x: (a?: T) => U`).
fn hasTopLevelDefault(param: []const u8) bool {
    var depth: isize = 0;
    for (param, 0..) |c, i| {
        if (c == ch.CH_LPAREN or c == ch.CH_LBRACE or c == ch.CH_LBRACKET or c == ch.CH_LANGLE) {
            depth += 1;
        } else if (c == ch.CH_RPAREN or c == ch.CH_RBRACE or c == ch.CH_RBRACKET or (c == ch.CH_RANGLE and !(i > 0 and param[i - 1] == ch.CH_EQUAL))) {
            depth -= 1;
        } else if (c == ch.CH_EQUAL and depth == 0) {
            const next: u8 = if (i + 1 < param.len) param[i + 1] else 0;
            if (next != ch.CH_RANGLE and next != ch.CH_EQUAL) return true;
        }
    }
    return false;
}

const param_passthrough_table: [256]bool = blk: {
    var table: [256]bool = @splat(false);
    for ("'\"`/()<>[]{}:,=@") |byte| table[byte] = true;
    break :blk table;
};

/// Classify a built DTS parameter as `.optional`, `.required`, or `.other` (`...rest` / `this`)
/// without tokenizing, so `normalizeDefaultParameterOrder` only runs when an optional param
/// precedes a required one (<1% of signatures).
fn builtParamKind(param: []const u8) enum { optional, required, other } {
    if (param.len == 0) return .other;
    if (param.len >= 3 and param[0] == '.' and param[1] == '.' and param[2] == '.') return .other;
    var i: usize = 0;
    if (param[0] == '{' or param[0] == '[') {
        const open = param[0];
        const close: u8 = if (open == '{') '}' else ']';
        var depth: usize = 1;
        i = 1;
        while (i < param.len and depth > 0) : (i += 1) {
            const c = param[i];
            if (c == '\'' or c == '"' or c == '`') {
                i = quotedValueEnd(param, i, c) - 1;
                continue;
            }
            if (c == open) depth += 1 else if (c == close) depth -= 1;
        }
    } else {
        while (i < param.len and module_specifiers.ident_char_table[param[i]]) i += 1;
        if (i == 4 and std.mem.eql(u8, param[0..4], "this")) return .other;
    }
    while (i < param.len and param[i] <= 32) i += 1;
    if (i < param.len and param[i] == '?') return .optional;
    return .required;
}

pub fn buildDtsParams(s: *Scanner, raw_params: []const u8) []const u8 {
    if (raw_params.len < 2) return "()";
    const inner = std.mem.trim(u8, raw_params[1 .. raw_params.len - 1], " \t\r\n");
    if (inner.len == 0) return "()";

    // Fast path: single-pass analysis — allow { and [ in type positions (after colon).
    // Only reject destructuring ({ or [ before colon), defaults (=), decorators (@),
    // comments (/* or //), and leading parameter modifiers (only checked before colon,
    // so `readonly T[]` in a type annotation stays on the zero-alloc passthrough!).
    // Multiline parameter lists with depth-0 newlines collapse into one buffer
    // without splitting/rejoining individual parameters.
    const has_newline = ch.indexOfChar(raw_params, '\n', 0) != null;
    if (inner.len > 0) {
        var depth: isize = 0;
        var seen_colon = false;
        var at_param_start = true;
        var colons: usize = 0;
        var commas: usize = 0;
        var can_passthrough = true;
        var fp_i: usize = 0;
        while (fp_i < inner.len) {
            if (at_param_start) {
                while (fp_i < inner.len and (inner[fp_i] == ' ' or inner[fp_i] == '\t' or inner[fp_i] == '\r' or inner[fp_i] == '\n')) fp_i += 1;
                if (fp_i >= inner.len) break;
                const sc = inner[fp_i];
                if (sc == 'p' or sc == 'r' or sc == 'o') {
                    for (types.PARAM_MODIFIERS) |mod| {
                        const word_end = fp_i + mod.len;
                        if (ch.startsWith(inner[fp_i..], mod) and word_end < inner.len and !ch.isIdentChar(inner[word_end])) {
                            const rest = std.mem.trimStart(u8, inner[word_end..], " \t\r\n");
                            if (rest.len > 0 and rest[0] != ':' and rest[0] != '?' and rest[0] != '=' and rest[0] != ',') {
                                can_passthrough = false;
                                break;
                            }
                        }
                    }
                    if (!can_passthrough) break;
                }
                at_param_start = false;
            }
            while (fp_i < inner.len and !param_passthrough_table[inner[fp_i]]) {
                if (has_newline and inner[fp_i] == '\n' and depth > 0) {
                    can_passthrough = false;
                    break;
                }
                fp_i += 1;
            }
            if (!can_passthrough or fp_i >= inner.len) break;
            const c = inner[fp_i];
            switch (c) {
                '\'', '"', '`' => {
                    if (has_newline) {
                        can_passthrough = false;
                        break;
                    }
                    fp_i = quotedValueEnd(inner, fp_i, c);
                    continue;
                },
                '/' => {
                    if (fp_i + 1 < inner.len and (inner[fp_i + 1] == '*' or inner[fp_i + 1] == '/')) {
                        can_passthrough = false;
                        break;
                    }
                },
                '(', '<' => depth += 1,
                ')' => depth -= 1,
                '>' => if (fp_i == 0 or inner[fp_i - 1] != ch.CH_EQUAL) {
                    depth -= 1;
                },
                '{', '[' => {
                    if (depth == 0 and !seen_colon) {
                        can_passthrough = false;
                        break;
                    }
                    depth += 1;
                },
                '}', ']' => depth -= 1,
                ':' => if (depth == 0) {
                    colons += 1;
                    seen_colon = true;
                },
                ',' => if (depth == 0) {
                    if (!seen_colon) {
                        can_passthrough = false;
                        break;
                    }
                    commas += 1;
                    seen_colon = false;
                    at_param_start = true;
                },
                '=' => if (depth == 0 and (fp_i + 1 >= inner.len or (inner[fp_i + 1] != ch.CH_RANGLE and inner[fp_i + 1] != ch.CH_EQUAL))) {
                    can_passthrough = false;
                    break;
                },
                '@' => if (depth == 0) {
                    can_passthrough = false;
                    break;
                },
                else => unreachable,
            }
            fp_i += 1;
        }
        if (can_passthrough and seen_colon and colons >= commas + 1) {
            if (!has_newline) return raw_params;
            if (s.allocator.alloc(u8, inner.len + 2)) |buf| {
                var out_pos: usize = 0;
                buf[out_pos] = '(';
                out_pos += 1;
                var d: isize = 0;
                var idx: usize = 0;
                while (idx < inner.len) {
                    const ch_i = inner[idx];
                    if (ch_i == '(' or ch_i == '<' or ch_i == '{' or ch_i == '[') {
                        d += 1;
                        buf[out_pos] = ch_i;
                        out_pos += 1;
                        idx += 1;
                    } else if (ch_i == ')' or ch_i == '}' or ch_i == ']' or (ch_i == '>' and (idx == 0 or inner[idx - 1] != '='))) {
                        d -= 1;
                        buf[out_pos] = ch_i;
                        out_pos += 1;
                        idx += 1;
                    } else if (d == 0 and ch_i == ',') {
                        while (out_pos > 1 and (buf[out_pos - 1] == ' ' or buf[out_pos - 1] == '\t' or buf[out_pos - 1] == '\r' or buf[out_pos - 1] == '\n')) out_pos -= 1;
                        buf[out_pos] = ',';
                        out_pos += 1;
                        buf[out_pos] = ' ';
                        out_pos += 1;
                        idx += 1;
                        while (idx < inner.len and (inner[idx] == ' ' or inner[idx] == '\t' or inner[idx] == '\r' or inner[idx] == '\n')) idx += 1;
                    } else {
                        buf[out_pos] = ch_i;
                        out_pos += 1;
                        idx += 1;
                    }
                }
                while (out_pos > 1 and (buf[out_pos - 1] == ' ' or buf[out_pos - 1] == '\t' or buf[out_pos - 1] == '\r' or buf[out_pos - 1] == '\n')) out_pos -= 1;
                buf[out_pos] = ')';
                out_pos += 1;
                return buf[0..out_pos];
            } else |_| {}
        }
    }

    // Split parameters by comma at depth 0 (stack-buffered for <=16 params)
    var stack_params: [16][]const u8 = undefined;
    var stack_len: usize = 0;
    var heap_params: ?std.array_list.Managed([]const u8) = null;
    defer if (heap_params) |*hp| hp.deinit();
    var param_start: usize = 0;
    var depth: isize = 0;
    var angle_depth: isize = 0;
    var in_default = false;
    var in_str = false;
    var str_ch: u8 = 0;
    var skip_next = false;

    var in_block_comment = false;
    var skip_to_eol = false;
    var skip_until: usize = 0;
    for (inner, 0..) |c, i| {
        if (i < skip_until) continue;
        if (skip_next) {
            skip_next = false;
            continue;
        }
        if (skip_to_eol) {
            if (c == '\n') skip_to_eol = false;
            continue;
        }
        if (in_block_comment) {
            if (c == '/' and i > 0 and inner[i - 1] == '*') in_block_comment = false;
            continue;
        }
        if (in_str) {
            if (c == ch.CH_BACKSLASH) {
                skip_next = true; // skip the escaped character
                continue;
            }
            if (c == str_ch) in_str = false;
            continue;
        }
        // Skip block and line comments — JSDoc prose can contain unmatched
        // quote chars (e.g. apostrophe in "error's") that would otherwise
        // trip the scanner into a string-literal mode it never escapes.
        if (c == '/' and i + 1 < inner.len) {
            const nc = inner[i + 1];
            if (nc == '*') {
                in_block_comment = true;
                continue;
            }
            if (nc == '/') {
                skip_to_eol = true;
                continue;
            }
            if (lexical.isRegexStart(inner, i)) {
                skip_until = lexical.skipRegex(inner, i);
                continue;
            }
        }
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE or c == ch.CH_BACKTICK) {
            in_str = true;
            str_ch = c;
            continue;
        }
        if (c == ch.CH_LPAREN or c == ch.CH_LBRACE or c == ch.CH_LBRACKET) {
            depth += 1;
        } else if (c == ch.CH_RPAREN or c == ch.CH_RBRACE or c == ch.CH_RBRACKET) {
            if (depth > 0) depth -= 1;
        } else if (c == ch.CH_LANGLE) {
            if (!in_default) {
                angle_depth += 1;
            } else if (depth == 0) {
                if (findDefaultGenericClose(inner, i)) |close| {
                    skip_until = close + 1;
                }
            }
        } else if (c == ch.CH_RANGLE and !(i > 0 and inner[i - 1] == ch.CH_EQUAL)) {
            if (!in_default and angle_depth > 0) angle_depth -= 1;
        } else if (c == ch.CH_EQUAL and depth == 0 and angle_depth == 0 and !in_default and
            (i + 1 >= inner.len or (inner[i + 1] != ch.CH_RANGLE and inner[i + 1] != ch.CH_EQUAL)))
        {
            in_default = true;
        } else if (c == ch.CH_COMMA and depth == 0 and angle_depth == 0) {
            const item = stripParamComments(s, std.mem.trim(u8, inner[param_start..i], " \t\r\n"));
            if (heap_params) |*hp| {
                hp.append(item) catch |err| {
                    s.pending_error = err;
                    return "()";
                };
            } else if (stack_len < stack_params.len) {
                stack_params[stack_len] = item;
                stack_len += 1;
            } else {
                var hp = std.array_list.Managed([]const u8).init(s.allocator);
                hp.ensureTotalCapacity(32) catch |err| {
                    s.pending_error = err;
                    return "()";
                };
                hp.appendSliceAssumeCapacity(&stack_params);
                hp.appendAssumeCapacity(item);
                heap_params = hp;
            }
            param_start = i + 1;
            in_default = false;
        }
    }
    const last_item = stripParamComments(s, std.mem.trim(u8, inner[param_start..], " \t\r\n"));
    const params_slice: [][]const u8 = if (heap_params) |*hp| blk: {
        hp.append(last_item) catch |err| {
            s.pending_error = err;
            return "()";
        };
        break :blk hp.items;
    } else if (stack_len < stack_params.len) blk: {
        stack_params[stack_len] = last_item;
        stack_len += 1;
        break :blk stack_params[0..stack_len];
    } else blk: {
        var hp = std.array_list.Managed([]const u8).init(s.allocator);
        hp.ensureTotalCapacity(32) catch |err| {
            s.pending_error = err;
            return "()";
        };
        hp.appendSliceAssumeCapacity(&stack_params);
        hp.appendAssumeCapacity(last_item);
        heap_params = hp;
        break :blk heap_params.?.items;
    };

    // Inferred defaults can expand a short call into an arbitrarily large
    // object annotation. Materialize once and size from the emitted text.
    var total_len: usize = 2;
    var parameter_count: usize = 0;
    var saw_optional = false;
    var needs_order_norm = false;
    for (params_slice) |*param| {
        if (param.len == 0) continue;
        param.* = buildSingleDtsParam(s, param.*);
        if (param.len == 0) continue;
        if (!needs_order_norm) {
            switch (builtParamKind(param.*)) {
                .optional => saw_optional = true,
                .required => if (saw_optional) {
                    needs_order_norm = true;
                },
                .other => {},
            }
        }
        if (parameter_count > 0) total_len += 2;
        total_len += param.len;
        parameter_count += 1;
    }
    const buf = s.allocator.alloc(u8, total_len) catch |err| {
        s.pending_error = err;
        return "()";
    };
    var pos: usize = 0;
    buf[pos] = '(';
    pos += 1;
    var first = true;
    for (params_slice) |param| {
        if (param.len == 0) continue;
        if (!first) {
            @memcpy(buf[pos..][0..2], ", ");
            pos += 2;
        }
        first = false;
        @memcpy(buf[pos..][0..param.len], param);
        pos += param.len;
    }
    buf[pos] = ')';
    pos += 1;
    if (!needs_order_norm) return buf[0..pos];
    const result = parameter_order.normalizeDefaultParameterOrder(s.allocator, buf[0..pos]) catch |err| {
        s.pending_error = err;
        return buf[0..pos];
    };
    if (result.ptr != buf.ptr) s.allocator.free(buf);
    return result;
}

/// The declaration of an object binding defaulted to `{}` whose elements all
/// have defaults, or null for any other parameter.
fn defaultedBindingParam(s: *Scanner, pattern: []const u8, initializer: []const u8) ?[]const u8 {
    const elements = (parameter_order.defaultedObjectBinding(s.allocator, pattern, initializer) catch |err| {
        s.pending_error = err;
        return null;
    }) orelse return null;
    const element_types = s.allocator.alloc([]const u8, elements.len) catch |err| {
        s.pending_error = err;
        return null;
    };
    for (elements, 0..) |element, index| element_types[index] = inferTypeFromDefault(s, element.value);
    return parameter_order.defaultedObjectBindingParameter(s.allocator, elements, element_types) catch |err| {
        s.pending_error = err;
        return null;
    };
}

/// Strip leading parameter decorators (`@dec`, `@ns.dec<T>("a)")`, `@(expr)()`) from a parameter slice.
fn stripLeadingParamDecorators(raw: []const u8) []const u8 {
    var p = raw;
    while (p.len > 0 and p[0] == '@') {
        var di: usize = 1;
        while (di < p.len and ch.isWhitespace(p[di])) di += 1;
        if (di < p.len and p[di] == ch.CH_LPAREN) {
            di = skipBalancedDelimInSlice(p, di, ch.CH_LPAREN, ch.CH_RPAREN);
        } else {
            while (di < p.len and ch.isIdentChar(p[di])) di += 1;
        }
        while (di < p.len) {
            const before_ws = di;
            while (di < p.len and ch.isWhitespace(p[di])) di += 1;
            if (di < p.len and p[di] == ch.CH_DOT and (di + 1 >= p.len or p[di + 1] != ch.CH_DOT)) {
                di += 1;
                while (di < p.len and ch.isWhitespace(p[di])) di += 1;
                while (di < p.len and ch.isIdentChar(p[di])) di += 1;
            } else if (di < p.len and p[di] == ch.CH_LANGLE) {
                di = skipBalancedDelimInSlice(p, di, ch.CH_LANGLE, ch.CH_RANGLE);
            } else if (di < p.len and p[di] == ch.CH_LBRACKET) {
                di = skipBalancedDelimInSlice(p, di, ch.CH_LBRACKET, ch.CH_RBRACKET);
            } else if (di < p.len and p[di] == ch.CH_LPAREN) {
                di = skipBalancedDelimInSlice(p, di, ch.CH_LPAREN, ch.CH_RPAREN);
            } else {
                di = before_ws;
                break;
            }
        }
        p = std.mem.trim(u8, p[di..], " \t\r\n");
    }
    return p;
}

fn skipBalancedDelimInSlice(p: []const u8, start: usize, open: u8, close: u8) usize {
    var di = start + 1;
    var depth: isize = 1;
    while (di < p.len and depth > 0) {
        const c = p[di];
        if (c == '\'' or c == '"' or c == '`') {
            di = quotedValueEnd(p, di, c);
            continue;
        }
        if (c == open) depth += 1 else if (c == close and !(close == ch.CH_RANGLE and di > 0 and p[di - 1] == ch.CH_EQUAL)) depth -= 1;
        di += 1;
    }
    return di;
}

/// Build a single DTS parameter from raw source text
pub fn buildSingleDtsParam(s: *Scanner, raw: []const u8) []const u8 {
    var p = std.mem.trim(u8, raw, " \t\r\n");

    // Handle decorators first (e.g. `@dec ...args: string[]`)
    if (p.len > 0 and p[0] == '@') p = stripLeadingParamDecorators(p);

    // Handle rest parameter
    const is_rest = ch.startsWith(p, "...");
    if (is_rest) p = std.mem.trim(u8, p[3..], " \t\r\n");

    // Strip parameter modifiers — fast-fail by first byte. The 5 PARAM_MODIFIERS
    // ("public", "protected", "private", "readonly", "override") all start with
    // 'p', 'r', or 'o', so we can reject most bytes in O(1) without iterating
    // the full list.
    var stripped = true;
    while (stripped and p.len > 0) {
        stripped = false;
        const c0 = p[0];
        if (c0 != 'p' and c0 != 'r' and c0 != 'o') break;
        for (types.PARAM_MODIFIERS) |mod| {
            if (p.len > mod.len and ch.startsWith(p, mod) and !ch.isIdentChar(p[mod.len])) {
                const rest = std.mem.trim(u8, p[mod.len..], " \t\r\n");
                // `override: T`, `readonly?: T`, `public = 1`...: the word is the
                // parameter's name, not a modifier.
                if (rest.len > 0 and (rest[0] == ':' or rest[0] == '=' or rest[0] == ',' or (rest[0] == '?' and rest.len > 1 and rest[1] == ':'))) break;
                p = rest;
                stripped = true;
                break;
            }
        }
    }

    // Find : and = at depth 0
    var colon_idx: ?usize = null;
    var equal_idx: ?usize = null;
    var depth: isize = 0;
    var in_str2 = false;
    var str_ch2: u8 = 0;
    var skip_next2 = false;

    var in_block_comment2 = false;
    var skip_to_eol2 = false;
    var skip_until: usize = 0;
    for (p, 0..) |c, i| {
        if (i < skip_until) continue;
        if (skip_next2) {
            skip_next2 = false;
            continue;
        }
        if (skip_to_eol2) {
            if (c == '\n') skip_to_eol2 = false;
            continue;
        }
        if (in_block_comment2) {
            if (c == '/' and i > 0 and p[i - 1] == '*') in_block_comment2 = false;
            continue;
        }
        if (in_str2) {
            if (c == ch.CH_BACKSLASH) {
                skip_next2 = true;
                continue;
            }
            if (c == str_ch2) in_str2 = false;
            continue;
        }
        // Skip block and line comments before string-mode detection so JSDoc
        // apostrophes (e.g. "error's") don't trigger an unclosed string.
        if (c == '/' and i + 1 < p.len) {
            const nc = p[i + 1];
            if (nc == '*') {
                in_block_comment2 = true;
                continue;
            }
            if (nc == '/') {
                skip_to_eol2 = true;
                continue;
            }
            if (lexical.isRegexStart(p, i)) {
                skip_until = lexical.skipRegex(p, i);
                continue;
            }
        }
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE or c == ch.CH_BACKTICK) {
            in_str2 = true;
            str_ch2 = c;
            continue;
        }
        if (c == ch.CH_LPAREN or c == ch.CH_LBRACE or c == ch.CH_LBRACKET or c == ch.CH_LANGLE) {
            depth += 1;
        } else if (c == ch.CH_RPAREN or c == ch.CH_RBRACE or c == ch.CH_RBRACKET or (c == ch.CH_RANGLE and !(i > 0 and p[i - 1] == ch.CH_EQUAL))) {
            // The `>` of an arrow (`=>`) closes nothing.
            depth -= 1;
        } else if (depth == 0) {
            if (c == ch.CH_COLON and colon_idx == null) {
                colon_idx = i;
            } else if (c == ch.CH_EQUAL and equal_idx == null) {
                // Check it's not == or =>
                const not_double = i == 0 or p[i - 1] != ch.CH_EQUAL;
                const not_arrow = i + 1 >= p.len or (p[i + 1] != ch.CH_EQUAL and p[i + 1] != ch.CH_RANGLE);
                if (not_double and not_arrow) {
                    equal_idx = i;
                }
            }
        }
    }

    var name: []const u8 = undefined;
    var param_type: []const u8 = undefined;
    const has_default = equal_idx != null;

    if (colon_idx) |ci| {
        if (equal_idx == null or ci < equal_idx.?) {
            name = std.mem.trim(u8, p[0..ci], " \t\r\n");
            if (equal_idx) |ei| {
                param_type = std.mem.trim(u8, p[ci + 1 .. ei], " \t\r\n");
            } else {
                param_type = std.mem.trim(u8, p[ci + 1 ..], " \t\r\n");
            }
        } else {
            name = std.mem.trim(u8, p[0..equal_idx.?], " \t\r\n");
            param_type = inferTypeFromDefault(s, std.mem.trim(u8, p[equal_idx.? + 1 ..], " \t\r\n"));
        }
    } else if (equal_idx) |ei| {
        name = std.mem.trim(u8, p[0..ei], " \t\r\n");
        param_type = inferTypeFromDefault(s, std.mem.trim(u8, p[ei + 1 ..], " \t\r\n"));
    } else {
        name = p;
        param_type = "unknown";
    }

    // `{ ssl = true } = {}` declares each element's type, as tsc does.
    if (!is_rest and equal_idx != null and (colon_idx == null or colon_idx.? > equal_idx.?)) {
        if (defaultedBindingParam(s, name, p[equal_idx.? + 1 ..])) |declared| return declared;
    }

    // Clean destructured patterns: strip defaults and preserve rest bindings
    if (name.len > 0 and (name[0] == '{' or name[0] == '[')) {
        name = cleanDestructuredPattern(s.allocator, name);
    }

    // Handle optional marker
    const is_optional = (name.len > 0 and name[name.len - 1] == '?') or has_default;
    if (name.len > 0 and name[name.len - 1] == '?') {
        name = std.mem.trim(u8, name[0 .. name.len - 1], " \t\r\n");
    }
    const opt_marker: []const u8 = if (is_optional and !is_rest) "?" else "";

    // Build result — direct alloc (no ArrayList overhead)
    const rest_prefix: []const u8 = if (is_rest) "..." else "";
    const total = rest_prefix.len + name.len + opt_marker.len + 2 + param_type.len;
    const result_buf = s.allocator.alloc(u8, total) catch |err| {
        s.pending_error = err;
        return "unknown: unknown";
    };
    var rp: usize = 0;
    if (is_rest) {
        @memcpy(result_buf[rp..][0..3], "...");
        rp += 3;
    }
    @memcpy(result_buf[rp..][0..name.len], name);
    rp += name.len;
    @memcpy(result_buf[rp..][0..opt_marker.len], opt_marker);
    rp += opt_marker.len;
    @memcpy(result_buf[rp..][0..2], ": ");
    rp += 2;
    @memcpy(result_buf[rp..][0..param_type.len], param_type);
    rp += param_type.len;
    return result_buf[0..rp];
}

/// Clean a destructured pattern by stripping default values while preserving rest bindings.
/// E.g., "{ name, age = 0, ...props }" becomes "{ name, age, ...props }"
/// Also handles multiline patterns like:
/// "{\n  name,\n  headers = { ... },\n}" → "{\n  name,\n  headers,\n}"
fn cleanDestructuredPattern(alloc: std.mem.Allocator, pattern: []const u8) []const u8 {
    // Fast path: without defaults or newlines the binding needs no changes.
    // Rest bindings are part of the declaration grammar. The previous
    // code always allocated and walked the entire pattern.
    const has_eq = ch.indexOfChar(pattern, '=', 0) != null;
    const has_nl = ch.indexOfChar(pattern, '\n', 0) != null;
    if (!has_eq and !has_nl) return pattern;

    var result = std.array_list.Managed(u8).init(alloc);
    result.ensureTotalCapacity(pattern.len) catch {};
    var i: usize = 0;
    var depth: isize = 0;
    var in_str = false;
    var str_c: u8 = 0;

    while (i < pattern.len) : (i += 1) {
        const c = pattern[i];

        // Preserve block and line comments verbatim (useful JSDoc) but skip
        // parsing inside them so apostrophes in prose (e.g. "error's") don't
        // put us in an inescapable string mode.
        if (!in_str and c == '/' and i + 1 < pattern.len) {
            const nc = pattern[i + 1];
            if (nc == '*') {
                const start = i;
                var j = i + 2;
                while (j + 1 < pattern.len and !(pattern[j] == '*' and pattern[j + 1] == '/')) : (j += 1) {}
                const end = if (j + 1 < pattern.len) j + 2 else pattern.len;
                result.appendSlice(pattern[start..end]) catch {};
                i = end - 1; // loop's += 1 advances past
                continue;
            }
            if (nc == '/') {
                const start = i;
                var j = i;
                while (j < pattern.len and pattern[j] != '\n') : (j += 1) {}
                result.appendSlice(pattern[start..j]) catch {};
                i = if (j == 0) 0 else j - 1; // loop's += 1 lands on the newline
                continue;
            }
        }

        // String tracking
        if (!in_str and (c == '\'' or c == '"' or c == '`')) {
            in_str = true;
            str_c = c;
            result.append(c) catch {};
            continue;
        }
        if (in_str) {
            result.append(c) catch {};
            if (c == '\\' and i + 1 < pattern.len) {
                i += 1;
                result.append(pattern[i]) catch {};
                continue;
            }
            if (c == str_c) in_str = false;
            continue;
        }

        // Track depth
        if (c == '{' or c == '[' or c == '(') depth += 1;
        if (c == '}' or c == ']' or c == ')') depth -= 1;

        // Strip defaults in each nested binding while retaining rest elements.
        if (depth >= 1) {
            // Skip "= value" default values
            if (c == '=' and i + 1 < pattern.len and pattern[i + 1] != '>' and (i == 0 or pattern[i - 1] != '!')) {
                // Skip whitespace before '='
                while (result.items.len > 0 and (result.items[result.items.len - 1] == ' ' or result.items[result.items.len - 1] == '\t')) {
                    _ = result.pop();
                }
                // Skip the default value: everything up to ',' or '}'/']' at this depth
                i += 1; // skip '='
                var inner_depth: isize = 0;
                while (i < pattern.len) {
                    const dc = pattern[i];
                    // Comments and regexes use the same lexical boundaries as
                    // the scanner, so their punctuation cannot end a default.
                    if (!in_str and dc == '/' and i + 1 < pattern.len) {
                        if (pattern[i + 1] == '/') {
                            while (i < pattern.len and pattern[i] != '\n') : (i += 1) {}
                            continue;
                        }
                        if (pattern[i + 1] == '*') {
                            const end = ch.indexOf(pattern, "*/", i + 2);
                            i = if (end) |offset| offset + 2 else pattern.len;
                            continue;
                        }
                        if (lexical.isRegexStart(pattern, i)) {
                            i = lexical.skipRegex(pattern, i);
                            continue;
                        }
                    }
                    if (!in_str and (dc == '\'' or dc == '"' or dc == '`')) {
                        in_str = true;
                        str_c = dc;
                        i += 1;
                        continue;
                    }
                    if (in_str) {
                        if (dc == '\\' and i + 1 < pattern.len) {
                            i += 2;
                            continue;
                        }
                        if (dc == str_c) in_str = false;
                        i += 1;
                        continue;
                    }
                    if (dc == '{' or dc == '[' or dc == '(') inner_depth += 1;
                    if (dc == '}' or dc == ']' or dc == ')') {
                        if (inner_depth == 0) break; // Hit the closing brace
                        inner_depth -= 1;
                    }
                    if (dc == ',' and inner_depth == 0) break;
                    i += 1;
                }
                // Don't advance i further — the loop's :i+=1 will handle it,
                // but we need to emit the comma or closing brace
                i -= 1; // compensate for the loop's += 1
                continue;
            }
        }

        result.append(c) catch {};
    }

    const cleaned = result.toOwnedSlice() catch return pattern;

    // If the pattern contains newlines, try to collapse to single line if short enough.
    // indexOfChar is the SIMD-optimized single-byte search.
    if (ch.indexOfChar(cleaned, '\n', 0) != null) {
        // Collapse newlines and extra whitespace to single spaces
        var collapsed = std.array_list.Managed(u8).init(alloc);
        collapsed.ensureTotalCapacity(cleaned.len) catch {};
        var in_ws = false;
        for (cleaned) |c2| {
            if (c2 == '\n' or c2 == '\r' or c2 == ' ' or c2 == '\t') {
                if (!in_ws) {
                    collapsed.append(' ') catch {};
                    in_ws = true;
                }
            } else {
                collapsed.append(c2) catch {};
                in_ws = false;
            }
        }
        const collapsed_str = std.mem.trim(u8, collapsed.items, " \t\r\n");
        if (collapsed_str.len <= 40) {
            return collapsed_str;
        }
        // Keep multiline but normalize indent
        var normalized = std.array_list.Managed(u8).init(alloc);
        normalized.ensureTotalCapacity(cleaned.len) catch {};
        var line_start: usize = 0;
        var ci: usize = 0;
        while (ci <= cleaned.len) : (ci += 1) {
            if (ci == cleaned.len or cleaned[ci] == '\n') {
                const line = std.mem.trim(u8, cleaned[line_start..ci], " \t\r\n");
                if (line.len > 0) {
                    if (normalized.items.len > 0) normalized.append('\n') catch {};
                    if (line[0] == '{' or line[0] == '}' or line[0] == '[' or line[0] == ']') {
                        normalized.appendSlice(line) catch {};
                    } else {
                        normalized.appendSlice("  ") catch {};
                        normalized.appendSlice(line) catch {};
                    }
                }
                line_start = ci + 1;
            }
        }
        return normalized.toOwnedSlice() catch cleaned;
    }

    return cleaned;
}

// ========================================================================
// Function extraction
// ========================================================================

/// Extract a function declaration and build DTS text
pub fn extractFunction(s: *Scanner, decl_start: usize, is_exported: bool, is_async: bool, is_default: bool) ?Declaration {
    s.pos += 8; // skip 'function'
    s.skipWhitespaceAndComments();

    const is_generator = s.pos < s.len and s.source[s.pos] == ch.CH_STAR;
    if (is_generator) {
        s.pos += 1;
        s.skipWhitespaceAndComments();
    }

    const name = s.readIdent();
    if (name.len == 0 and !is_default) return null;
    s.skipWhitespaceAndComments();

    const generics = extractGenerics(s);
    s.skipWhitespaceAndComments();

    const raw_params = extractParamList(s);
    s.skipWhitespaceAndComments();

    var return_type = extractReturnType(s);
    const has_explicit_return_type = return_type.len > 0;
    if (return_type.len == 0) {
        if (is_async and is_generator) {
            return_type = "AsyncGenerator<unknown, void, unknown>";
        } else if (is_generator) {
            return_type = "Generator<unknown, void, unknown>";
        } else if (is_async) {
            return_type = "Promise<void>";
        } else {
            return_type = "void";
        }
    }

    s.skipWhitespaceAndComments();
    var has_body = false;
    if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
        has_body = true;
        const body_start = s.pos;
        _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
        // Isolated mode prefers annotations, but an unannotated function still
        // returns what its body returns (matching the TypeScript emitter);
        // declaring it `void` unread published functions as returning nothing.
        if (!has_explicit_return_type and is_generator) {
            return_type = type_inf.inferGeneratorBodyReturnTypeGeneric(s.allocator, s.source[body_start..s.pos], raw_params, is_async, 0, s, generics) catch |err| blk: {
                s.pending_error = err;
                break :blk return_type;
            };
        } else if (!has_explicit_return_type) {
            const inferred = type_inf.inferFunctionBodyReturnTypeGeneric(s.allocator, s.source[body_start..s.pos], raw_params, 0, s, generics) catch |err| blk: {
                s.pending_error = err;
                break :blk return_type;
            };
            return_type = if (is_async)
                type_inf.wrapAsyncReturnType(s.allocator, inferred) catch |err| blk: {
                    s.pending_error = err;
                    break :blk inferred;
                }
            else
                inferred;
        }
    } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
        s.pos += 1;
    }

    const dts_params = buildDtsParams(s, raw_params);
    const func_name = if (name.len > 0) name else "default";
    // An anonymous default export is `export default function (...)`;
    // `default` is its binding name, not part of the emitted syntax.
    const text_name: []const u8 = if (name.len == 0 and is_default) "" else func_name;

    // Build DTS text — single alloc + memcpy is cheaper than ArrayList init +
    // multiple appendSlice + toOwnedSlice for the fixed-shape function header.
    // `export default function foo()` keeps its `default` keyword in DTS:
    // `declare` is not allowed alongside `default`, and emitting
    // `export declare function ...` would silently drop the default-export
    // signal that consumers (and the dtsx TS reference impl) preserve.
    const export_prefix: []const u8 = if (is_default) "export default function " else if (is_exported) "export declare function " else "declare function ";
    const colon_sep = ": ";
    const total = export_prefix.len + text_name.len + generics.len +
        dts_params.len + colon_sep.len + return_type.len + 1; // +1 for ';'
    const dts_text = blk: {
        const buf = s.allocator.alloc(u8, total) catch |err| {
            s.pending_error = err;
            break :blk @as([]const u8, "");
        };
        var tp: usize = 0;
        @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
        tp += export_prefix.len;
        @memcpy(buf[tp..][0..text_name.len], text_name);
        tp += text_name.len;
        @memcpy(buf[tp..][0..generics.len], generics);
        tp += generics.len;
        @memcpy(buf[tp..][0..dts_params.len], dts_params);
        tp += dts_params.len;
        @memcpy(buf[tp..][0..colon_sep.len], colon_sep);
        tp += colon_sep.len;
        @memcpy(buf[tp..][0..return_type.len], return_type);
        tp += return_type.len;
        buf[tp] = ';';
        break :blk @as([]const u8, buf);
    };
    const comments = extractLeadingComments(s, decl_start);

    if (has_body) {
        s.putFuncBodyIndex(s.declarations.items.len);
    }

    return .{
        .kind = .function_decl,
        .name = func_name,
        .text = dts_text,
        .is_exported = is_exported,
        .is_default = is_default,
        .is_async = is_async,
        .is_generator = is_generator,
        .generics = generics,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
        .has_body = has_body,
    };
}

// ========================================================================
// Variable extraction
// ========================================================================

/// Extract variable declaration(s)
pub fn extractVariable(s: *Scanner, decl_start: usize, kind: []const u8, is_exported: bool) []const Declaration {
    return extractVariableChecked(s, decl_start, kind, is_exported) catch |err| {
        s.pending_error = err;
        s.pos = s.len;
        return &.{};
    };
}

/// Fast-path for simple callable variable initializers (`(...) =>`, `async (...) =>`,
/// `function(...) {`, `async function(...) {`, or parenthesized non-callable `(expr)`).
/// Returns `true` when handled without needing `s.readInitializerType()` (which triggers
/// whole-file `sourceTokens()` lexing).
fn trySkipSimpleCallableHeader(s: *Scanner) bool {
    const saved = s.pos;
    if (s.pos >= s.len) return true;
    const c = s.source[s.pos];
    if (c == ch.CH_LPAREN) {
        _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
        s.skipWhitespaceAndComments();
        if (s.pos + 1 < s.len and s.source[s.pos] == '=' and s.source[s.pos + 1] == '>') return true;
        if (s.pos < s.len and s.source[s.pos] == ':') {
            s.pos = saved;
            return false;
        }
        // Not an arrow signature (e.g. parenthesized expression `(a + b)`): restore and skip readInitializerType.
        s.pos = saved;
        return true;
    }
    if (c == 'a' and s.matchWord("async")) {
        s.pos += 5;
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_LPAREN) {
            _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
            s.skipWhitespaceAndComments();
            if (s.pos + 1 < s.len and s.source[s.pos] == '=' and s.source[s.pos + 1] == '>') return true;
            if (s.pos < s.len and s.source[s.pos] == ':') {
                s.pos = saved;
                return false;
            }
            s.pos = saved;
            return true;
        }
        if (s.matchWord("function")) {
            s.pos += 8;
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_STAR) {
                s.pos += 1;
                s.skipWhitespaceAndComments();
            }
            if (s.pos < s.len and ch.isIdentStart(s.source[s.pos])) {
                _ = s.readIdent();
                s.skipWhitespaceAndComments();
            }
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LPAREN) {
                _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
                s.skipWhitespaceAndComments();
                if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) return true;
            }
            s.pos = saved;
            return false;
        }
        // `async x => ...` or identifier `async`
        s.pos = saved;
        return true;
    }
    if (c == 'f' and s.matchWord("function")) {
        s.pos += 8;
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_STAR) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
        }
        if (s.pos < s.len and ch.isIdentStart(s.source[s.pos])) {
            _ = s.readIdent();
            s.skipWhitespaceAndComments();
        }
        if (s.pos < s.len and s.source[s.pos] == ch.CH_LPAREN) {
            _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) return true;
        }
        s.pos = saved;
        return false;
    }
    return false;
}

fn extractVariableChecked(s: *Scanner, decl_start: usize, kind: []const u8, is_exported: bool) ![]const Declaration {
    s.pos += kind.len; // skip const/let/var
    s.skipWhitespaceAndComments();

    var results = std.array_list.Managed(Declaration).init(s.allocator);
    defer results.deinit();
    try results.ensureTotalCapacity(2);

    if (s.pos >= s.len) return try results.toOwnedSlice();

    while (s.pos < s.len) {
        const c = s.source[s.pos];
        const pattern_start = s.pos;
        var pattern: ?[]const u8 = null;
        var names = binding_patterns.Names{ .allocator = s.allocator, .source = s.source, .counter = &s.binding_name_counter };
        const name = if (c == ch.CH_LBRACE or c == ch.CH_LBRACKET) blk: {
            _ = s.findMatchingClose(c, if (c == ch.CH_LBRACE) ch.CH_RBRACE else ch.CH_RBRACKET);
            pattern = s.source[pattern_start..s.pos];
            break :blk try names.next();
        } else s.readIdent();
        if (name.len == 0) {
            s.skipToStatementEnd();
            return try results.toOwnedSlice();
        }
        s.skipWhitespaceAndComments();

        var type_annotation: []const u8 = "";
        var initializer_text: []const u8 = "";
        var initializer_start: usize = 0;
        var is_as_const = false;

        // Type annotation
        if (s.pos < s.len and s.source[s.pos] == ch.CH_COLON) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
            const type_start = s.pos;
            var depth: isize = 0;
            while (s.pos < s.len) {
                if (s.skipNonCode()) continue;
                const tc = s.source[s.pos];
                if (tc == ch.CH_LPAREN or tc == ch.CH_LBRACE or tc == ch.CH_LBRACKET or tc == ch.CH_LANGLE) {
                    depth += 1;
                } else if (tc == ch.CH_RPAREN or tc == ch.CH_RBRACE or tc == ch.CH_RBRACKET or (tc == ch.CH_RANGLE and !s.isArrowGT())) {
                    depth -= 1;
                } else if (depth == 0 and (tc == ch.CH_SEMI or tc == ch.CH_COMMA or
                    (tc == ch.CH_EQUAL and (s.pos + 1 >= s.len or s.source[s.pos + 1] != ch.CH_RANGLE))))
                {
                    // The equals in an arrow belongs to the annotation, not
                    // the initializer. isArrowGT above handles its other half.
                    break;
                }
                if (depth == 0 and s.checkASITopLevel()) break;
                s.pos += 1;
            }
            type_annotation = s.sliceTrimmed(type_start, s.pos);
        }

        // Initializer
        if (s.pos < s.len and s.source[s.pos] == ch.CH_EQUAL) {
            const skip_isolated_initializer = s.isolated_declarations and type_annotation.len > 0 and (!s.keep_comments or !type_inf.isGenericType(type_annotation));
            {
                s.pos += 1;
                s.skipWhitespaceAndComments();
                const init_start = s.pos;
                initializer_start = init_start;
                // Only proven type syntax hides initializer separators.
                {
                    var depth: isize = 0;
                    var jsx_depth: isize = 0;
                    var completed_operand_end: ?usize = null;
                    // Only a parsed runtime signature can hide its type's line
                    // breaks; contextual type words may also be value names.
                    if (s.pos < s.len and (s.source[s.pos] == ch.CH_LPAREN or s.source[s.pos] == ch.CH_LANGLE or s.matchWord("function") or s.matchWord("async"))) {
                        if (!trySkipSimpleCallableHeader(s)) {
                            if (try s.readInitializerType(s.pos, init_start, null)) |signature| {
                                if (signature.parameters) s.pos = signature.end;
                            }
                        }
                    }
                    while (s.pos < s.len) {
                        // SIMD fast-skip: bulk-skip bytes that can't be structural
                        if (depth > 0) {
                            while (s.pos + 16 <= s.len) {
                                const chunk: @Vector(16, u8) = s.source[s.pos..][0..16].*;
                                const interesting = (chunk == @as(@Vector(16, u8), @splat(ch.CH_LPAREN))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RPAREN))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACKET))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACKET))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LANGLE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RANGLE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_SQUOTE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_DQUOTE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_SLASH)));
                                if (@reduce(.Or, interesting)) {
                                    const mask: u16 = @bitCast(interesting);
                                    s.pos += @ctz(mask);
                                    break;
                                }
                                s.pos += 16;
                            }
                        } else {
                            while (s.pos + 16 <= s.len) {
                                const chunk: @Vector(16, u8) = s.source[s.pos..][0..16].*;
                                const interesting = (chunk == @as(@Vector(16, u8), @splat(ch.CH_LPAREN))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RPAREN))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LBRACKET))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RBRACKET))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LANGLE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_RANGLE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_SQUOTE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_DQUOTE))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_BACKTICK))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_SLASH))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_SEMI))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_COMMA))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_LF))) |
                                    (chunk == @as(@Vector(16, u8), @splat(ch.CH_CR)));
                                if (@reduce(.Or, interesting)) {
                                    const mask: u16 = @bitCast(interesting);
                                    s.pos += @ctz(mask);
                                    break;
                                }
                                s.pos += 16;
                            }
                        }
                        if (s.pos >= s.len) break;
                        if (depth == 0 and jsx_depth == 0 and try s.checkASIAfterInitializer(init_start, completed_operand_end)) break;
                        if (s.skipNonCode()) continue;
                        const ic = s.source[s.pos];
                        if (ic == ch.CH_LANGLE) {
                            // `<=`, `<<`, or `< ` (comparison operator with space) cannot start type arguments or a JSX tag.
                            const next_lt = if (s.pos + 1 < s.len) s.source[s.pos + 1] else 0;
                            if (next_lt == '=' or next_lt == '<' or next_lt == ' ' or next_lt == '\t') {
                                s.pos += 1;
                                continue;
                            }
                            const span = if (depth == 0 and jsx_depth == 0) try s.readInitializerType(s.pos, init_start, completed_operand_end) else null;
                            if (span != null and (span.?.parameters or span.?.complete_operand or s.jsx_syntax == false)) {
                                s.pos = span.?.end;
                                completed_operand_end = if (span.?.complete_operand) span.?.end else null;
                                continue;
                            }
                            const tag = if (jsx_depth > 0 or ((s.pos + 1 >= s.len or s.source[s.pos + 1] != '/') and lexical.canStartJsx(s.source, s.pos))) try s.readJsxTag(s.pos) else null;
                            if (tag) |jsx_tag| {
                                jsx_depth = @max(0, jsx_depth + jsx_tag.delta);
                                s.pos = jsx_tag.end + 1;
                                if (jsx_depth == 0) completed_operand_end = s.pos;
                                continue;
                            } else if (jsx_depth == 0) {
                                if (span) |assertion| {
                                    s.pos = assertion.end;
                                    completed_operand_end = if (assertion.complete_operand) assertion.end else null;
                                    continue;
                                }
                            }
                        } else if (ic == ch.CH_LPAREN or ic == ch.CH_LBRACE or ic == ch.CH_LBRACKET) {
                            depth += 1;
                        } else if (ic == ch.CH_RPAREN or ic == ch.CH_RBRACE or ic == ch.CH_RBRACKET) {
                            depth -= 1;
                        } else if (depth == 0 and jsx_depth == 0 and (ic == ch.CH_SEMI or ic == ch.CH_COMMA)) {
                            break;
                        }
                        s.pos += 1;
                    }
                }
                // A comment after the value (`= 1 // note`) is not part of it.
                initializer_text = if (skip_isolated_initializer) "" else withoutTrailingComments(s.sliceTrimmed(init_start, s.pos));
                const stripped_as_const = type_inf.stripTrailingAsConst(initializer_text);
                if (stripped_as_const != null or std.mem.eql(u8, initializer_text, "const")) {
                    is_as_const = true;
                    if (type_annotation.len == 0) {
                        const val = stripped_as_const orelse initializer_text;
                        const lit = inferLiteralType(s.allocator, val);
                        if (!std.mem.eql(u8, lit, "unknown")) {
                            type_annotation = lit;
                        }
                    }
                } else if (type_annotation.len == 0) {
                    // `x as const satisfies T` is a `T`, as in the TypeScript emitter.
                    const as_type = (if (ch.contains(initializer_text, "satisfies")) type_inf.extractSatisfiesType(initializer_text) else null) orelse extractAssertion(initializer_text);
                    if (as_type) |t| type_annotation = t;
                }
            }
        }

        // Skip comma or semicolon
        if (s.pos < s.len) {
            const sc = s.source[s.pos];
            if (sc == ch.CH_SEMI) s.pos += 1;
        }

        const comments = if (results.items.len == 0) extractLeadingComments(s, decl_start) else null;
        if (type_annotation.len == 0 and initializer_text.len > 0) {
            if (try @import("class_expressions.zig").resolve(s, initializer_text)) |class_type| type_annotation = class_type;
        }
        const final_type = if (type_annotation.len > 0) type_annotation else "unknown";

        // Build DTS text — direct alloc (no ArrayList overhead).
        const exported = is_exported and pattern == null;
        const variable_kind: []const u8 = if (pattern != null) "const" else kind;
        const export_prefix: []const u8 = if (exported) "export " else "";
        const declare_kw = "declare ";
        const total = export_prefix.len + declare_kw.len + variable_kind.len + 1 + name.len + 2 + final_type.len + 1;
        const text_buf = blk: {
            const buf = try s.allocator.alloc(u8, total);
            var tp: usize = 0;
            @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
            tp += export_prefix.len;
            @memcpy(buf[tp..][0..declare_kw.len], declare_kw);
            tp += declare_kw.len;
            @memcpy(buf[tp..][0..variable_kind.len], variable_kind);
            tp += variable_kind.len;
            buf[tp] = ' ';
            tp += 1;
            @memcpy(buf[tp..][0..name.len], name);
            tp += name.len;
            @memcpy(buf[tp..][0..2], ": ");
            tp += 2;
            @memcpy(buf[tp..][0..final_type.len], final_type);
            tp += final_type.len;
            buf[tp] = ';';
            break :blk @as([]const u8, buf);
        };

        // Store the variable kind in modifiers
        const mods = try s.allocator.alloc([]const u8, 1);
        mods[0] = variable_kind;

        const declaration: Declaration = .{
            .kind = .variable_decl,
            .name = name,
            .text = text_buf,
            .is_exported = exported,
            .modifiers = mods,
            .type_annotation = type_annotation,
            .preserve_type_annotation = type_annotation.len > 0,
            .value = initializer_text,
            .initializer_start = initializer_start,
            .leading_comments = comments,
            .start = decl_start,
            .end = s.pos,
        };
        if (pattern) |binding| {
            const projected = try binding_patterns.projectBindingPattern(s.allocator, &names, .{ .pattern = binding, .pattern_offset = pattern_start, .root = declaration, .kind = kind, .exported = is_exported, .comments = comments });
            try results.appendSlice(projected);
        } else try results.append(declaration);

        if (s.pos < s.len and s.source[s.pos] == ch.CH_COMMA) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
            continue;
        }
        break;
    }

    return try results.toOwnedSlice();
}

// ========================================================================
// Interface extraction
// ========================================================================

/// Extract interface declaration
pub fn extractInterface(s: *Scanner, decl_start: usize, is_exported: bool) Declaration {
    return extractInterfaceDefault(s, decl_start, is_exported, false);
}

pub fn extractInterfaceDefault(s: *Scanner, decl_start: usize, is_exported: bool, is_default: bool) Declaration {
    s.pos += 9; // skip 'interface'
    s.skipWhitespaceAndComments();

    const name = s.readIdent();
    s.skipWhitespaceAndComments();

    const generics = extractGenerics(s);
    s.skipWhitespaceAndComments();

    var extends_clause: []const u8 = "";
    if (s.matchWord("extends")) {
        s.pos += 7;
        s.skipWhitespaceAndComments();
        const ext_start = s.pos;
        var depth: isize = 0;
        while (s.pos < s.len) {
            if (!return_type_special_table[s.source[s.pos]]) {
                s.pos = skipToTypeSpecial(s.source, s.pos);
                continue;
            }
            if (s.skipNonCode()) continue;
            const c = s.source[s.pos];
            if (c == ch.CH_LANGLE) {
                depth += 1;
            } else if (c == ch.CH_RANGLE and !s.isArrowGT()) {
                depth -= 1;
            } else if (c == ch.CH_LBRACE and depth == 0) {
                break;
            }
            s.pos += 1;
        }
        extends_clause = s.sliceTrimmed(ext_start, s.pos);
    }

    s.skipWhitespaceAndComments();
    const body_start = s.pos;
    const raw_body = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) s.extractBraceBlock() else "{}";
    const body = cleanBraceBlock(s, raw_body);

    // Zero-copy fast path: when the cleaned body is still a direct slice of
    // `s.source` and the header is already canonical `[export ]interface ... { ... }`
    // (or `export default interface ...` / `declare interface ...`), slice `s.source`
    // directly with zero allocation and zero memcpy. `emitter.zig` prepends `declare `
    // straight into the final output buffer.
    const export_prefix: []const u8 = if (is_default) "export default " else if (is_exported) "export " else "";
    const declare_kw: []const u8 = if (is_default) "interface " else "declare interface ";
    const extends_kw: []const u8 = if (extends_clause.len > 0) " extends " else "";
    const body_is_source_slice = body.len > 0 and body.ptr == raw_body.ptr and body_start < s.len and s.source[body_start] == ch.CH_LBRACE;
    const text = blk: {
        if (body_is_source_slice) {
            const body_end = body_start + body.len;
            const raw_decl = s.source[decl_start..body_end];
            const clean_prefix_len: usize = if (is_default)
                "export default interface ".len
            else if (is_exported)
                "export interface ".len
            else
                "interface ".len;
            const clean_expected = clean_prefix_len + name.len + generics.len + extends_kw.len + extends_clause.len + 1 + body.len;
            if (raw_decl.len == clean_expected and
                ((is_default and ch.startsWith(raw_decl, "export default interface ")) or
                    (!is_default and is_exported and ch.startsWith(raw_decl, "export interface ")) or
                    (!is_default and !is_exported and ch.startsWith(raw_decl, "interface "))) and
                s.source[body_start - 1] == ' ' and
                (extends_clause.len == 0 or ch.startsWith(raw_decl[clean_prefix_len + name.len + generics.len ..], " extends ")))
            {
                break :blk raw_decl;
            }
        }
        const total = export_prefix.len + declare_kw.len + name.len + generics.len +
            extends_kw.len + extends_clause.len + 1 + body.len;
        const buf = s.allocator.alloc(u8, total) catch break :blk @as([]const u8, "");
        var tp: usize = 0;
        @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
        tp += export_prefix.len;
        @memcpy(buf[tp..][0..declare_kw.len], declare_kw);
        tp += declare_kw.len;
        @memcpy(buf[tp..][0..name.len], name);
        tp += name.len;
        @memcpy(buf[tp..][0..generics.len], generics);
        tp += generics.len;
        @memcpy(buf[tp..][0..extends_kw.len], extends_kw);
        tp += extends_kw.len;
        @memcpy(buf[tp..][0..extends_clause.len], extends_clause);
        tp += extends_clause.len;
        buf[tp] = ' ';
        tp += 1;
        @memcpy(buf[tp..][0..body.len], body);
        tp += body.len;
        break :blk @as([]const u8, buf);
    };

    const comments = extractLeadingComments(s, decl_start);

    return .{
        .kind = .interface_decl,
        .name = name,
        .text = text,
        .is_exported = is_exported,
        .extends_clause = extends_clause,
        .generics = generics,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
    };
}

// ========================================================================
// Type alias extraction
// ========================================================================

/// Extract type alias declaration
pub fn extractTypeAlias(s: *Scanner, decl_start: usize, is_exported: bool) Declaration {
    s.pos += 4; // skip 'type'
    s.skipWhitespaceAndComments();

    const name = s.readIdent();
    s.skipWhitespaceAndComments();

    const generics = extractGenerics(s);
    s.skipWhitespaceAndComments();

    if (s.pos < s.len and s.source[s.pos] == ch.CH_EQUAL) s.pos += 1;
    s.skipWhitespaceAndComments();

    const src = s.source;
    const len = s.len;
    const type_start = s.pos;
    var pos = type_start;
    var depth: isize = 0;
    var last_code_end = type_start;
    while (pos < len) {
        if (!return_type_special_table[src[pos]]) {
            const next_pos = skipToTypeSpecial(src, pos);
            var code_end = next_pos;
            while (code_end > pos and (src[code_end - 1] == ' ' or src[code_end - 1] == '\t')) code_end -= 1;
            if (code_end > pos) last_code_end = code_end;
            pos = next_pos;
            continue;
        }
        const c = src[pos];
        switch (c) {
            '\'', '"', '`', '/' => {
                const before = pos;
                s.pos = pos;
                if (s.skipNonCode()) {
                    pos = s.pos;
                    // Literal types end an operand; comments do not replace the last
                    // significant token when deciding whether a newline ends a type.
                    if (c != ch.CH_SLASH) {
                        last_code_end = pos;
                    } else if (depth == 0 and (std.mem.indexOfScalar(u8, src[before..pos], '\n') != null or std.mem.indexOfScalar(u8, src[before..pos], '\r') != null) and typeAliasLineBoundary(s, last_code_end)) {
                        break;
                    }
                    continue;
                }
                last_code_end = pos + 1;
                pos += 1;
            },
            '(', '{', '[', '<' => {
                depth += 1;
                last_code_end = pos + 1;
                pos += 1;
            },
            ')', ']' => {
                depth -= 1;
                last_code_end = pos + 1;
                pos += 1;
            },
            '}' => {
                if (depth == 0) break;
                depth -= 1;
                last_code_end = pos + 1;
                pos += 1;
            },
            '>' => {
                if (!(pos > 0 and src[pos - 1] == ch.CH_EQUAL)) depth -= 1;
                last_code_end = pos + 1;
                pos += 1;
            },
            ';' => {
                if (depth == 0) break;
                last_code_end = pos + 1;
                pos += 1;
            },
            '\n', '\r' => {
                if (depth == 0) {
                    s.pos = pos;
                    if (typeAliasLineBoundary(s, last_code_end)) break;
                }
                pos += 1;
            },
            else => unreachable,
        }
    }
    s.pos = pos;
    const type_body = s.sliceTrimmed(type_start, pos);
    if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;

    // Zero-copy fast path when source already has canonical `[export ]type name<G> = body`.
    const export_prefix: []const u8 = if (is_exported) "export " else "";
    const type_kw = "type ";
    const eq_sep = " = ";
    const total = export_prefix.len + type_kw.len + name.len + generics.len + eq_sep.len + type_body.len;
    const text = blk: {
        if (type_body.len > 0) {
            const src_base = @intFromPtr(s.source.ptr);
            const body_addr = @intFromPtr(type_body.ptr);
            if (body_addr >= src_base and body_addr <= src_base + s.len) {
                const body_offset = body_addr - src_base;
                const eq_offset = decl_start + export_prefix.len + type_kw.len + name.len + generics.len;
                if (body_offset == eq_offset + 3 and
                    ch.startsWith(s.source[decl_start..], export_prefix) and
                    ch.startsWith(s.source[decl_start + export_prefix.len ..], type_kw) and
                    ch.startsWith(s.source[eq_offset..], eq_sep))
                {
                    break :blk s.source[decl_start .. decl_start + total];
                }
            }
        }
        const buf = s.allocator.alloc(u8, total) catch break :blk @as([]const u8, "");
        var tp: usize = 0;
        @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
        tp += export_prefix.len;
        @memcpy(buf[tp..][0..type_kw.len], type_kw);
        tp += type_kw.len;
        @memcpy(buf[tp..][0..name.len], name);
        tp += name.len;
        @memcpy(buf[tp..][0..generics.len], generics);
        tp += generics.len;
        @memcpy(buf[tp..][0..eq_sep.len], eq_sep);
        tp += eq_sep.len;
        @memcpy(buf[tp..][0..type_body.len], type_body);
        tp += type_body.len;
        break :blk @as([]const u8, buf);
    };

    const comments = extractLeadingComments(s, decl_start);

    return .{
        .kind = .type_decl,
        .name = name,
        .text = text,
        .is_exported = is_exported,
        .generics = generics,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
    };
}

/// Function-local types can precede runtime statements as well as declarations.
/// Respect ASI without absorbing a following return into the published alias,
/// while keeping multiline unions, queries and conditional types together.
fn typeAliasLineBoundary(s: *Scanner, last_code_end: usize) bool {
    if (last_code_end == 0) return false;
    const last = s.source[last_code_end - 1];
    if (std.mem.indexOfScalar(u8, ".|&<,=?:([", last) != null) return false;
    if (last == '>' and last_code_end > 1 and s.source[last_code_end - 2] == '=') return false;
    if (ch.isIdentChar(last)) {
        var start = last_code_end;
        while (start > 0 and ch.isIdentChar(s.source[start - 1])) start -= 1;
        const word = s.source[start..last_code_end];
        inline for (.{ "typeof", "keyof", "infer", "readonly", "unique", "new", "abstract", "asserts", "is", "extends", "in", "import" }) |prefix| {
            if (std.mem.eql(u8, word, prefix)) return false;
        }
    }
    const saved_pos = s.pos;
    const saved_trivia_end = s.last_trivia_end;
    const saved_trivia_comment = s.last_trivia_had_comment;
    defer {
        s.pos = saved_pos;
        s.last_trivia_end = saved_trivia_end;
        s.last_trivia_had_comment = saved_trivia_comment;
    }
    s.skipWhitespaceAndComments();
    if (s.pos >= s.len) return true;
    if (std.mem.indexOfScalar(u8, "|&[.<?:", s.source[s.pos]) != null) return false;
    if (s.matchWord("extends") or s.matchWord("is") or std.mem.startsWith(u8, s.source[s.pos..], "=>")) return false;
    return true;
}

// ========================================================================
// Enum extraction
// ========================================================================

/// Extract enum declaration
pub fn extractEnum(s: *Scanner, decl_start: usize, is_exported: bool, is_const: bool) Declaration {
    s.pos += 4; // skip 'enum'
    s.skipWhitespaceAndComments();

    const name = s.readIdent();
    s.skipWhitespaceAndComments();

    if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
        _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
    }

    const raw_text = s.sliceTrimmed(decl_start, s.pos);
    const comments = extractLeadingComments(s, decl_start);

    // Store const modifier
    const mods: ?[]const []const u8 = if (is_const) blk: {
        const mod_list = s.allocator.alloc([]const u8, 1) catch break :blk null;
        mod_list[0] = "const";
        break :blk mod_list;
    } else null;

    return .{
        .kind = .enum_decl,
        .name = name,
        .text = raw_text,
        .is_exported = is_exported,
        .modifiers = mods,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
    };
}

// ========================================================================
// Class extraction
// ========================================================================

/// Extract class declaration and build DTS
/// A template literal with no substitutions, which tsc types as a string literal.
fn isPlainTemplateLiteral(text: []const u8) bool {
    if (text.len < 2 or text[0] != '`' or text[text.len - 1] != '`') return false;
    var i: usize = 1;
    while (i < text.len - 1) : (i += 1) {
        const c = text[i];
        if (c == '\\') {
            i += 1;
            continue;
        }
        if (c == '`' or (c == '$' and i + 1 < text.len and text[i + 1] == '{')) return false;
    }
    return true;
}

/// A string, substitution-free template, number, bigint or boolean literal:
/// the initializers whose `readonly` field tsc types as the literal itself.
fn isPrimitiveLiteralText(value: []const u8) bool {
    const text = std.mem.trim(u8, value, " \t\r\n");
    if (std.mem.eql(u8, text, "true") or std.mem.eql(u8, text, "false")) return true;
    if (isNumericLiteral(text) or isBigIntLiteral(text) or isPlainTemplateLiteral(text)) return true;
    return isSingleStringLiteral(text);
}

pub fn extractClass(s: *Scanner, decl_start: usize, is_exported: bool, is_abstract: bool, is_default: bool) Declaration {
    s.pos += 5; // skip 'class'
    s.skipWhitespaceAndComments();

    const name_raw = if (s.matchWord("extends") or s.matchWord("implements")) "" else s.readIdent();
    const name = if (name_raw.len > 0) name_raw else blk: {
        var anon: []const u8 = "AnonymousClass";
        if (ch.indexOf(s.source, anon, 0) != null) {
            var suffix: usize = 1;
            while (ch.indexOf(s.source, anon, 0) != null) : (suffix += 1) {
                anon = std.fmt.allocPrint(s.allocator, "AnonymousClass_{d}", .{suffix}) catch break;
            }
        }
        break :blk anon;
    };
    s.skipWhitespaceAndComments();

    const generics = extractGenerics(s);
    s.skipWhitespaceAndComments();

    var extends_clause: []const u8 = "";
    if (s.matchWord("extends")) {
        s.pos += 7;
        s.skipWhitespaceAndComments();
        const ext_start = s.pos;
        var expect_class_body = s.matchWord("class");
        var angle_depth: isize = 0;
        var paren_depth: isize = 0;
        var bracket_depth: isize = 0;
        var brace_depth: isize = 0;
        while (s.pos < s.len) {
            if (s.skipNonCode()) continue;
            const c = s.source[s.pos];
            if (c == ch.CH_LANGLE) {
                angle_depth += 1;
            } else if (c == ch.CH_RANGLE and !s.isArrowGT() and angle_depth > 0) {
                angle_depth -= 1;
            } else if (c == ch.CH_LPAREN) {
                paren_depth += 1;
            } else if (c == ch.CH_RPAREN and paren_depth > 0) {
                paren_depth -= 1;
            } else if (c == ch.CH_LBRACKET) {
                bracket_depth += 1;
            } else if (c == ch.CH_RBRACKET and bracket_depth > 0) {
                bracket_depth -= 1;
            } else if (c == ch.CH_LBRACE) {
                if (angle_depth == 0 and paren_depth == 0 and bracket_depth == 0 and brace_depth == 0) {
                    if (expect_class_body) {
                        expect_class_body = false;
                        brace_depth += 1;
                    } else {
                        break;
                    }
                } else {
                    brace_depth += 1;
                }
            } else if (c == ch.CH_RBRACE and brace_depth > 0) {
                brace_depth -= 1;
            } else if (angle_depth == 0 and paren_depth == 0 and bracket_depth == 0 and brace_depth == 0 and !expect_class_body and s.matchWord("implements")) {
                break;
            }
            s.pos += 1;
        }
        extends_clause = s.sliceTrimmed(ext_start, s.pos);
        const class_exprs = @import("class_expressions.zig");
        const unwrapped_ext = class_exprs.stripBalancedOuterParens(extends_clause);
        if (ch.startsWith(unwrapped_ext, "class") and (unwrapped_ext.len == 5 or !ch.isIdentChar(unwrapped_ext[5]))) {
            if (class_exprs.resolve(s, unwrapped_ext) catch |err| blk_err: {
                s.pending_error = err;
                break :blk_err null;
            }) |lowered| {
                if (ch.startsWith(lowered, "typeof ")) {
                    extends_clause = lowered[7..];
                }
            }
        }
    }

    var implements_text: []const u8 = "";
    if (s.matchWord("implements")) {
        s.pos += 10;
        s.skipWhitespaceAndComments();
        const impl_start = s.pos;
        var angle_depth: isize = 0;
        var paren_depth: isize = 0;
        var bracket_depth: isize = 0;
        var brace_depth: isize = 0;
        while (s.pos < s.len) {
            if (!return_type_special_table[s.source[s.pos]]) {
                s.pos = skipToTypeSpecial(s.source, s.pos);
                continue;
            }
            if (s.skipNonCode()) continue;
            const c = s.source[s.pos];
            if (c == ch.CH_LANGLE) {
                angle_depth += 1;
            } else if (c == ch.CH_RANGLE and !s.isArrowGT() and angle_depth > 0) {
                angle_depth -= 1;
            } else if (c == ch.CH_LPAREN) {
                paren_depth += 1;
            } else if (c == ch.CH_RPAREN and paren_depth > 0) {
                paren_depth -= 1;
            } else if (c == ch.CH_LBRACKET) {
                bracket_depth += 1;
            } else if (c == ch.CH_RBRACKET and bracket_depth > 0) {
                bracket_depth -= 1;
            } else if (c == ch.CH_LBRACE) {
                if (angle_depth == 0 and paren_depth == 0 and bracket_depth == 0 and brace_depth == 0) break;
                brace_depth += 1;
            } else if (c == ch.CH_RBRACE and brace_depth > 0) {
                brace_depth -= 1;
            }
            s.pos += 1;
        }
        implements_text = s.sliceTrimmed(impl_start, s.pos);
    }

    s.skipWhitespaceAndComments();
    const class_body = buildClassBodyDts(s, name);

    // Build DTS text — direct alloc + memcpy.
    const export_prefix: []const u8 = if (is_default) "export default " else if (is_exported) "export " else "";
    const declare_kw: []const u8 = if (is_default) "" else "declare ";
    const abstract_kw: []const u8 = if (is_abstract) "abstract " else "";
    const class_kw = "class ";
    const extends_sep: []const u8 = if (extends_clause.len > 0) " extends " else "";
    const implements_sep: []const u8 = if (implements_text.len > 0) " implements " else "";
    const total = export_prefix.len + declare_kw.len + abstract_kw.len + class_kw.len +
        name.len + generics.len + extends_sep.len + extends_clause.len +
        implements_sep.len + implements_text.len + 1 + class_body.len;
    const text = blk: {
        const buf = s.allocator.alloc(u8, total) catch |err| {
            s.pending_error = err;
            break :blk @as([]const u8, "");
        };
        var tp: usize = 0;
        @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
        tp += export_prefix.len;
        @memcpy(buf[tp..][0..declare_kw.len], declare_kw);
        tp += declare_kw.len;
        @memcpy(buf[tp..][0..abstract_kw.len], abstract_kw);
        tp += abstract_kw.len;
        @memcpy(buf[tp..][0..class_kw.len], class_kw);
        tp += class_kw.len;
        @memcpy(buf[tp..][0..name.len], name);
        tp += name.len;
        @memcpy(buf[tp..][0..generics.len], generics);
        tp += generics.len;
        @memcpy(buf[tp..][0..extends_sep.len], extends_sep);
        tp += extends_sep.len;
        @memcpy(buf[tp..][0..extends_clause.len], extends_clause);
        tp += extends_clause.len;
        @memcpy(buf[tp..][0..implements_sep.len], implements_sep);
        tp += implements_sep.len;
        @memcpy(buf[tp..][0..implements_text.len], implements_text);
        tp += implements_text.len;
        buf[tp] = ' ';
        tp += 1;
        @memcpy(buf[tp..][0..class_body.len], class_body);
        tp += class_body.len;
        break :blk @as([]const u8, buf);
    };

    const comments = extractLeadingComments(s, decl_start);

    return .{
        .kind = .class_decl,
        .name = name,
        .text = text,
        .is_exported = is_exported,
        .is_default = is_default,
        .extends_clause = extends_clause,
        .generics = generics,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
    };
}

/// Build class body DTS (members only, no implementations)
fn buildClassBodyDts(s: *Scanner, name: []const u8) []const u8 {
    const previous_name = s.class_name;
    s.class_name = name;
    defer s.class_name = previous_name;
    return buildClassBodyDtsChecked(s) catch |err| {
        s.pending_error = err;
        s.pos = s.len;
        return "{}";
    };
}

fn buildClassBodyDtsChecked(s: *Scanner) ![]const u8 {
    if (s.pos >= s.len or s.source[s.pos] != ch.CH_LBRACE) return "{}";
    s.pos += 1; // skip {
    s.skipWhitespaceAndComments();
    if (s.pos < s.len and s.source[s.pos] == ch.CH_RBRACE) {
        s.pos += 1;
        return "{}";
    }

    var members = std.array_list.Managed([]const u8).init(s.allocator);
    defer members.deinit();
    var fields = std.StringHashMap([]const u8).init(s.allocator);
    defer fields.deinit();
    var pending = std.array_list.Managed(@import("semantic_context.zig").PendingReturn).init(s.allocator);
    defer pending.deinit();
    const previous_static = s.class_receiver_static;
    const previous_fields = s.class_fields;
    const previous_returns = s.class_returns;
    s.class_fields = &fields;
    s.class_returns = &pending;
    defer {
        s.class_fields = previous_fields;
        s.class_returns = previous_returns;
        s.class_receiver_static = previous_static;
    }
    var private_members = std.StringHashMap(void).init(s.allocator);
    defer private_members.deinit();
    const PendingSetter = struct { key: []const u8, member_index: usize, prefix: []const u8, member_name: []const u8, param_name: []const u8 };
    var getter_indices = std.StringHashMap(usize).init(s.allocator);
    defer getter_indices.deinit();
    var pending_setters = std.array_list.Managed(PendingSetter).init(s.allocator);
    defer pending_setters.deinit();
    var ctor_overload_sigs: usize = 0;
    var method_overload_sigs: ?std.StringHashMap(void) = null;
    defer if (method_overload_sigs) |*map| map.deinit();

    while (s.pos < s.len) {
        s.skipWhitespaceAndComments();
        if (s.pos >= s.len) break;
        if (s.source[s.pos] == ch.CH_RBRACE) {
            s.pos += 1;
            break;
        }
        if (s.source[s.pos] == ch.CH_SEMI) {
            s.pos += 1;
            continue;
        }

        // Record member start offset; only extract leading comments if a field needs @defaultValue.
        s.member_start_pos = s.pos;

        // Skip leading class member decorators (single-line or multi-line: @dec, @a.b<T>(...), @(expr)())
        @import("scan_loop.zig").skipLeadingDecorators(s);
        if (s.pos >= s.len or s.source[s.pos] == ch.CH_RBRACE) {
            if (s.pos < s.len) s.pos += 1;
            break;
        }

        // Skip static blocks
        if (s.matchWord("static") and s.peekAfterWord("static") == ch.CH_LBRACE) {
            s.pos += 6;
            s.skipWhitespaceAndComments();
            _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
            continue;
        }

        // Collect modifiers
        var is_private = false;
        var is_protected = false;
        var is_static = false;
        var is_abstract = false;
        var is_readonly = false;
        var is_accessor = false;
        var is_async = false;

        while (true) {
            s.skipWhitespaceAndComments();
            if (s.pos >= s.len) break;
            // First-byte gate BEFORE readIdent/peekAfterWord: ~70% of class
            // members start with a non-modifier byte and break in 1 compare.
            const mc = s.source[s.pos];
            const modifier_len: usize = switch (mc) {
                'p' => if (s.matchWord("private")) 7 else if (s.matchWord("protected")) 9 else if (s.matchWord("public")) 6 else 0,
                's' => if (s.matchWord("static")) 6 else 0,
                'a' => if (s.matchWord("abstract")) 8 else if (s.matchWord("accessor")) 8 else if (s.matchWord("async")) 5 else 0,
                'r' => if (s.matchWord("readonly")) 8 else 0,
                'o' => if (s.matchWord("override")) 8 else 0,
                'd' => if (s.matchWord("declare")) 7 else 0,
                else => 0,
            };
            if (modifier_len == 0) break;
            // `async` as a method modifier does not permit a line terminator before the member name.
            if (mc == 'a' and modifier_len == 5) {
                var lb_pos = s.pos + 5;
                var has_lb = false;
                while (lb_pos < s.len) {
                    const lc = s.source[lb_pos];
                    if (lc == '\n' or lc == '\r') {
                        has_lb = true;
                        break;
                    }
                    if (lc == ' ' or lc == '\t') {
                        lb_pos += 1;
                    } else if (lc == '/' and lb_pos + 1 < s.len and s.source[lb_pos + 1] == '/') {
                        has_lb = true;
                        break;
                    } else if (lc == '/' and lb_pos + 1 < s.len and s.source[lb_pos + 1] == '*') {
                        const close_c = ch.indexOf(s.source, "*/", lb_pos + 2) orelse s.len;
                        if (ch.indexOfChar(s.source[lb_pos..close_c], '\n', 0) != null or ch.indexOfChar(s.source[lb_pos..close_c], '\r', 0) != null) {
                            has_lb = true;
                            break;
                        }
                        lb_pos = if (close_c < s.len) close_c + 2 else s.len;
                    } else break;
                }
                if (has_lb) break;
            }
            const next = s.peekAfterWord(s.source[s.pos .. s.pos + modifier_len]);
            if (next == '(' or next == '<' or next == '?' or next == '!' or next == ':' or next == '=' or next == ';' or next == '}') break;
            switch (mc) {
                'p' => {
                    if (modifier_len == 7) is_private = true else if (modifier_len == 9) is_protected = true;
                },
                's' => is_static = true,
                'a' => {
                    if (modifier_len == 5) is_async = true else if (s.source[s.pos + 1] == 'b') is_abstract = true else is_accessor = true;
                },
                'r' => is_readonly = true,
                else => {},
            }
            s.pos += modifier_len;
        }

        s.skipWhitespaceAndComments();
        if (s.pos >= s.len or s.source[s.pos] == ch.CH_RBRACE) break;

        // Private signatures erase implementation types but retain class identity.
        // Only run the speculative lookahead when the member is already private
        // or can start with `#`, `get/set #`, or `* #`.
        const member_start = s.pos;
        s.class_receiver_static = is_static;
        const first_mc = s.source[member_start];
        if (is_private or first_mc == '#' or first_mc == 'g' or first_mc == 's' or first_mc == '*') {
            if ((s.matchWord("get") or s.matchWord("set")) and isAccessorFollowed(s)) {
                s.pos += 3;
                s.skipWhitespaceAndComments();
            }
            if (s.pos < s.len and s.source[s.pos] == '*') {
                s.pos += 1;
                s.skipWhitespaceAndComments();
            }
            const private_name = s.readMemberName();
            s.pos = member_start;
            const hash_private = ch.startsWith(private_name, "#");
            if (hash_private) is_private = true;
            if (is_private and private_name.len > 0 and !std.mem.eql(u8, private_name, "constructor")) {
                const stub = if (hash_private) (if (is_static) "  static #private_static;" else "  #private;") else try std.fmt.allocPrint(s.allocator, "  private {s}{s}{s};", .{ if (is_static) "static " else "", if (is_accessor) "accessor " else "", private_name });
                const quoted = private_name[0] == '\'' or private_name[0] == '"';
                const decoded = if (quoted) try module_specifiers.decodeStringLiteral(s.allocator, private_name) else private_name;
                const identity = if (hash_private) (if (is_static) "static#" else "instance#") else try std.fmt.allocPrint(s.allocator, "{s}:{s}", .{ if (is_static) "static" else "instance", decoded });
                const entry = try private_members.getOrPut(identity);
                if (!entry.found_existing) try members.append(stub);
            }
        }
        // Parse all members with the same boundaries, even when only a brand is emitted.
        var discarded = std.array_list.Managed([]const u8).init(s.allocator);
        defer discarded.deinit();
        const output = if (is_private) &discarded else &members;

        // Build modifier prefix — direct alloc + memcpy beats ArrayList for the
        // ≤5 known fixed-length tokens. Saves an ArrayList init + toOwnedSlice
        // shrink per class member.
        const proto_len: usize = 2 +
            @as(usize, if (is_protected) "protected ".len else 0) +
            @as(usize, if (is_static) "static ".len else 0) +
            @as(usize, if (is_abstract) "abstract ".len else 0) +
            @as(usize, if (is_readonly) "readonly ".len else 0) +
            @as(usize, if (is_accessor) "accessor ".len else 0);
        const prefix: []const u8 = if (proto_len == 2) "  " else blk: {
            const pbuf = try s.allocator.alloc(u8, proto_len);
            pbuf[0] = ' ';
            pbuf[1] = ' ';
            var pp: usize = 2;
            if (is_protected) {
                @memcpy(pbuf[pp..][0.."protected ".len], "protected ");
                pp += "protected ".len;
            }
            if (is_static) {
                @memcpy(pbuf[pp..][0.."static ".len], "static ");
                pp += "static ".len;
            }
            if (is_abstract) {
                @memcpy(pbuf[pp..][0.."abstract ".len], "abstract ");
                pp += "abstract ".len;
            }
            if (is_readonly) {
                @memcpy(pbuf[pp..][0.."readonly ".len], "readonly ");
                pp += "readonly ".len;
            }
            if (is_accessor) {
                @memcpy(pbuf[pp..][0.."accessor ".len], "accessor ");
                pp += "accessor ".len;
            }
            break :blk @as([]const u8, pbuf);
        };

        // Detect member type
        if (s.matchWord("constructor")) {
            s.pos += 11;
            s.skipWhitespaceAndComments();
            const raw_params = extractParamList(s);
            s.skipWhitespaceAndComments();

            // Extract parameter properties
            try extractParamProperties(s, raw_params, &members);

            // Skip constructor body; strip implementation signature when overloads precede it.
            var has_body = false;
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
                has_body = true;
                _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
            } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                s.pos += 1;
            }

            if (has_body and ctor_overload_sigs > 0) continue;
            if (!has_body) ctor_overload_sigs += 1;

            const dts_params = if (is_private) "()" else buildDtsParams(s, raw_params);
            // Direct alloc — fixed-shape "  constructor<params>;".
            const ctor_prefix: []const u8 = if (is_private) "  private constructor" else if (is_protected) "  protected constructor" else "  constructor";
            const ctor_total = ctor_prefix.len + dts_params.len + 1;
            const ctor_buf = try s.allocator.alloc(u8, ctor_total);
            @memcpy(ctor_buf[0..ctor_prefix.len], ctor_prefix);
            @memcpy(ctor_buf[ctor_prefix.len..][0..dts_params.len], dts_params);
            ctor_buf[ctor_total - 1] = ';';
            try members.append(ctor_buf);
        } else if (s.matchWord("get") and isAccessorFollowed(s)) {
            s.pos += 3;
            s.skipWhitespaceAndComments();
            const member_name = s.readMemberName();
            if (ch.startsWith(member_name, "#")) {
                skipAccessorBody(s);
                continue;
            }
            s.skipWhitespaceAndComments();
            const raw_get_params = extractParamList(s);
            const get_params = if (raw_get_params.len > 2 and std.mem.trim(u8, raw_get_params[1 .. raw_get_params.len - 1], " \t\r\n").len > 0) buildDtsParams(s, raw_get_params) else "()";
            s.skipWhitespaceAndComments();
            const ret_type_raw = extractReturnType(s);
            var ret_type = if (ret_type_raw.len > 0) ret_type_raw else "unknown";
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
                const body_start = s.pos;
                _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
                // Isolated mode leaves an unannotated getter unknown, as the
                // TypeScript emitter does; only semantic mode reads its body.
                if (!s.isolated_declarations and ret_type_raw.len == 0) {
                    ret_type = (try @import("semantic_context.zig").deferReturn(s, s.source[body_start..s.pos], raw_get_params, "", false)) orelse type_inf.inferFunctionBodyReturnTypeScoped(s.allocator, s.source[body_start..s.pos], raw_get_params, 0, s) catch |err| {
                        s.pending_error = err;
                        return "{}";
                    };
                }
            } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                s.pos += 1;
            }
            // Direct alloc — fixed shape "<prefix>get <name><params>: <ret>;".
            const get_kw = "get ";
            const get_sep = ": ";
            const get_total = prefix.len + get_kw.len + member_name.len + get_params.len + get_sep.len + ret_type.len + 1;
            const get_buf = try s.allocator.alloc(u8, get_total);
            var gp: usize = 0;
            @memcpy(get_buf[gp..][0..prefix.len], prefix);
            gp += prefix.len;
            @memcpy(get_buf[gp..][0..get_kw.len], get_kw);
            gp += get_kw.len;
            @memcpy(get_buf[gp..][0..member_name.len], member_name);
            gp += member_name.len;
            @memcpy(get_buf[gp..][0..get_params.len], get_params);
            gp += get_params.len;
            @memcpy(get_buf[gp..][0..get_sep.len], get_sep);
            gp += get_sep.len;
            @memcpy(get_buf[gp..][0..ret_type.len], ret_type);
            gp += ret_type.len;
            get_buf[gp] = ';';
            if (!is_private) {
                const key = if (is_static) try std.fmt.allocPrint(s.allocator, "static:{s}", .{member_name}) else member_name;
                try getter_indices.put(key, members.items.len);
            }
            try output.append(get_buf);
        } else if (s.matchWord("set") and isAccessorFollowed(s)) {
            s.pos += 3;
            s.skipWhitespaceAndComments();
            const member_name = s.readMemberName();
            if (ch.startsWith(member_name, "#")) {
                skipAccessorBody(s);
                continue;
            }
            s.skipWhitespaceAndComments();
            const raw_params = extractParamList(s);
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
                _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
            } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                s.pos += 1;
            }
            const dts_params = buildDtsParams(s, raw_params);
            // Direct alloc — fixed shape "<prefix>set <name><params>;".
            const set_kw = "set ";
            const set_total = prefix.len + set_kw.len + member_name.len + dts_params.len + 1;
            const set_buf = try s.allocator.alloc(u8, set_total);
            var sp: usize = 0;
            @memcpy(set_buf[sp..][0..prefix.len], prefix);
            sp += prefix.len;
            @memcpy(set_buf[sp..][0..set_kw.len], set_kw);
            sp += set_kw.len;
            @memcpy(set_buf[sp..][0..member_name.len], member_name);
            sp += member_name.len;
            @memcpy(set_buf[sp..][0..dts_params.len], dts_params);
            sp += dts_params.len;
            set_buf[sp] = ';';
            if (!is_private and raw_params.len >= 2) {
                const raw_inner = std.mem.trim(u8, raw_params[1 .. raw_params.len - 1], " \t\r\n");
                if (raw_inner.len > 0 and type_inf.isIdentifierName(raw_inner)) {
                    const key = if (is_static) try std.fmt.allocPrint(s.allocator, "static:{s}", .{member_name}) else member_name;
                    try pending_setters.append(.{
                        .key = key,
                        .member_index = members.items.len,
                        .prefix = prefix,
                        .member_name = member_name,
                        .param_name = raw_inner,
                    });
                }
            }
            try output.append(set_buf);
        } else {
            // Regular method or property
            const is_generator = s.source[s.pos] == ch.CH_STAR;
            if (is_generator) {
                s.pos += 1;
                s.skipWhitespaceAndComments();
            }
            const member_name = s.readMemberName();
            if (member_name.len == 0) {
                s.skipClassMember();
                continue;
            }
            try handleMethodOrPropertyAfterName(s, member_name, prefix, is_static, is_readonly, is_generator, is_abstract, is_async, output, if (is_private) null else &method_overload_sigs);
        }
    }

    if (s.pending_error) |err| return err;
    for (pending.items) |item| {
        s.class_receiver_static = item.is_static;
        var inferred = try type_inf.inferFunctionBodyReturnTypeGeneric(s.allocator, item.body, item.parameters, 0, s, item.generics);
        if (item.is_async) inferred = try type_inf.wrapAsyncReturnType(s.allocator, inferred);
        for (members.items) |*member| {
            if (std.mem.indexOf(u8, member.*, item.marker) != null) {
                member.* = try std.mem.replaceOwned(u8, s.allocator, member.*, item.marker, try type_inf.indentNestedType(s.allocator, inferred));
                break;
            }
        }
    }
    for (pending_setters.items) |setter| {
        if (getter_indices.get(setter.key)) |getter_idx| {
            const getter_line = members.items[getter_idx];
            if (extractGetterReturnType(getter_line)) |gtype| {
                if (gtype.len > 0 and !std.mem.eql(u8, gtype, "unknown")) {
                    members.items[setter.member_index] = try std.fmt.allocPrint(s.allocator, "{s}set {s}({s}: {s});", .{ setter.prefix, setter.member_name, setter.param_name, gtype });
                }
            }
        }
    }
    if (members.items.len == 0) return "{}";

    // Join members — direct alloc + memcpy. Total = "{\n" + members joined by
    // '\n' + "\n}". Previously used ArrayList with per-member appendSlice + a
    // boundary conditional inside the loop.
    var total_len: usize = 4; // "{\n" (2) + "\n}" (2)
    for (members.items) |m| total_len += m.len;
    total_len += members.items.len - 1; // newlines between
    const buf = try s.allocator.alloc(u8, total_len);
    buf[0] = '{';
    buf[1] = '\n';
    var rp: usize = 2;
    @memcpy(buf[rp..][0..members.items[0].len], members.items[0]);
    rp += members.items[0].len;
    for (members.items[1..]) |m| {
        buf[rp] = '\n';
        rp += 1;
        @memcpy(buf[rp..][0..m.len], m);
        rp += m.len;
    }
    buf[rp] = '\n';
    rp += 1;
    buf[rp] = '}';
    rp += 1;
    return buf[0..rp];
}

fn extractGetterReturnType(getter_line: []const u8) ?[]const u8 {
    var i: usize = 0;
    var bracket_depth: usize = 0;
    while (i < getter_line.len) : (i += 1) {
        const c = getter_line[i];
        if (c == '\'' or c == '"') {
            i += 1;
            while (i < getter_line.len and getter_line[i] != c) : (i += 1) {
                if (getter_line[i] == '\\') i += 1;
            }
        } else if (c == '[') {
            bracket_depth += 1;
        } else if (c == ']' and bracket_depth > 0) {
            bracket_depth -= 1;
        } else if (c == '(' and bracket_depth == 0) {
            break;
        }
    }
    if (i >= getter_line.len) return null;
    var depth: usize = 0;
    var close: ?usize = null;
    while (i < getter_line.len) : (i += 1) {
        const c = getter_line[i];
        if (c == '\'' or c == '"') {
            i += 1;
            while (i < getter_line.len and getter_line[i] != c) : (i += 1) {
                if (getter_line[i] == '\\') i += 1;
            }
            continue;
        }
        if (c == '(') {
            depth += 1;
        } else if (c == ')') {
            depth -= 1;
            if (depth == 0) {
                close = i;
                break;
            }
        }
    }
    const close_idx = close orelse return null;
    var after = close_idx + 1;
    while (after < getter_line.len and ch.isWhitespace(getter_line[after])) after += 1;
    if (after >= getter_line.len or getter_line[after] != ':') return null;
    const end = if (getter_line.len > 0 and getter_line[getter_line.len - 1] == ';') getter_line.len - 1 else getter_line.len;
    return std.mem.trim(u8, getter_line[after + 1 .. end], " \t\r\n");
}

fn isAccessorFollowed(s: *const Scanner) bool {
    // Both "get" and "set" are 3 chars — the caller already verified one matched.
    // Inspect the byte at +3 directly instead of calling matchWord again.
    const next_after = s.peekAfterWord("get"); // length is what matters; "get".len == "set".len
    return next_after != 0 and (ch.isIdentStart(next_after) or (next_after >= '0' and next_after <= '9') or next_after == ch.CH_LBRACKET or next_after == ch.CH_HASH or next_after == ch.CH_SQUOTE or next_after == ch.CH_DQUOTE);
}

fn skipAccessorBody(s: *Scanner) void {
    s.skipWhitespaceAndComments();
    if (s.pos < s.len and s.source[s.pos] == ch.CH_LPAREN) _ = extractParamList(s);
    s.skipWhitespaceAndComments();
    _ = extractReturnType(s);
    s.skipWhitespaceAndComments();
    if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
        _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
    } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
        s.pos += 1;
    }
}

/// Handle method or property after reading member name
fn handleMethodOrPropertyAfterName(s: *Scanner, member_name: []const u8, mod_prefix: []const u8, is_static: bool, is_readonly: bool, is_generator: bool, is_abstract: bool, is_async: bool, members: *std.array_list.Managed([]const u8), method_overload_sigs: ?*?std.StringHashMap(void)) !void {
    const member_start_pos = s.member_start_pos;
    s.member_start_pos = null;
    var after_name_pos = s.pos;
    s.skipWhitespaceAndComments();
    if (s.pos >= s.len) return;

    var c = s.source[s.pos];
    var is_optional = false;
    if (c == ch.CH_QUESTION) {
        is_optional = true;
        s.pos += 1;
        after_name_pos = s.pos;
        s.skipWhitespaceAndComments();
    }
    // Definite assignment !
    if (s.pos < s.len and s.source[s.pos] == ch.CH_EXCL) {
        s.pos += 1;
        after_name_pos = s.pos;
        s.skipWhitespaceAndComments();
    }

    const next_ch: u8 = if (s.pos < s.len) s.source[s.pos] else 0;
    const trivia_after_name = s.source[after_name_pos..s.pos];
    const crossed_newline = ch.indexOfChar(trivia_after_name, '\n', 0) != null or ch.indexOfChar(trivia_after_name, '\r', 0) != null;

    if (next_ch == ch.CH_LPAREN or next_ch == ch.CH_LANGLE) {
        // Method
        const generics = if (next_ch == ch.CH_LANGLE) extractGenerics(s) else "";
        s.skipWhitespaceAndComments();
        const raw_params = extractParamList(s);
        s.skipWhitespaceAndComments();
        var ret_type = extractReturnType(s);
        const has_explicit_return_type = ret_type.len > 0;
        if (ret_type.len == 0) {
            if (is_async and is_generator) {
                ret_type = "AsyncGenerator<unknown, void, unknown>";
            } else if (is_generator) {
                ret_type = "Generator<unknown, void, unknown>";
            } else if (is_async) {
                ret_type = "Promise<void>";
            } else {
                ret_type = "void";
            }
        }
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
            const body_start = s.pos;
            _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
            if (method_overload_sigs) |sigs_slot| {
                if (sigs_slot.*) |*sigs| {
                    const key = if (is_static) try std.fmt.allocPrint(s.allocator, "static:{s}", .{member_name}) else member_name;
                    if (sigs.contains(key)) return;
                }
            }
            // Isolated mode reads an unannotated method's body too, as it does a function's.
            if (!has_explicit_return_type and is_generator) {
                const inferred = try type_inf.inferGeneratorBodyReturnTypeGeneric(s.allocator, s.source[body_start..s.pos], raw_params, is_async, 0, s, generics);
                ret_type = try type_inf.indentNestedType(s.allocator, inferred);
            } else if (!has_explicit_return_type) {
                const deferred = if (s.isolated_declarations) null else try @import("semantic_context.zig").deferReturn(s, s.source[body_start..s.pos], raw_params, generics, is_async);
                if (deferred) |marker| {
                    ret_type = marker;
                } else {
                    const inferred = try type_inf.inferFunctionBodyReturnTypeGeneric(s.allocator, s.source[body_start..s.pos], raw_params, 0, s, generics);
                    ret_type = try type_inf.indentNestedType(s.allocator, if (is_async) try type_inf.wrapAsyncReturnType(s.allocator, inferred) else inferred);
                }
            }
        } else {
            if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                s.pos += 1;
            }
            if (!is_abstract) {
                if (method_overload_sigs) |sigs_slot| {
                    if (sigs_slot.* == null) sigs_slot.* = std.StringHashMap(void).init(s.allocator);
                    const key = if (is_static) try std.fmt.allocPrint(s.allocator, "static:{s}", .{member_name}) else member_name;
                    try sigs_slot.*.?.put(key, {});
                }
            }
        }
        const dts_params = buildDtsParams(s, raw_params);
        const opt_mark: []const u8 = if (is_optional) "?" else "";

        // Generator methods use their return type in ambient declarations;
        // an emitted star would make the entire declaration invalid (TS1221).
        // Direct alloc: class methods are emitted in tight loops, so the
        // ArrayList overhead added up to a non-trivial fraction of class
        // emission time on member-heavy classes.
        const meth_total = mod_prefix.len + member_name.len + opt_mark.len +
            generics.len + dts_params.len + 2 + ret_type.len + 1;
        const meth_buf = try s.allocator.alloc(u8, meth_total);
        var mp: usize = 0;
        @memcpy(meth_buf[mp..][0..mod_prefix.len], mod_prefix);
        mp += mod_prefix.len;
        @memcpy(meth_buf[mp..][0..member_name.len], member_name);
        mp += member_name.len;
        @memcpy(meth_buf[mp..][0..opt_mark.len], opt_mark);
        mp += opt_mark.len;
        @memcpy(meth_buf[mp..][0..generics.len], generics);
        mp += generics.len;
        @memcpy(meth_buf[mp..][0..dts_params.len], dts_params);
        mp += dts_params.len;
        @memcpy(meth_buf[mp..][0..2], ": ");
        mp += 2;
        @memcpy(meth_buf[mp..][0..ret_type.len], ret_type);
        mp += ret_type.len;
        meth_buf[mp] = ';';
        try members.append(meth_buf);
    } else if (next_ch == ch.CH_COLON or next_ch == ch.CH_EQUAL or next_ch == ch.CH_SEMI or next_ch == ch.CH_RBRACE or next_ch == ch.CH_LF or next_ch == ch.CH_CR or crossed_newline) {
        // Property
        var prop_type: []const u8 = "";
        if (next_ch == ch.CH_COLON) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
            const type_start = s.pos;
            var depth: isize = 0;
            while (s.pos < s.len) {
                if (s.skipNonCode()) continue;
                c = s.source[s.pos];
                if (c == ch.CH_LPAREN or c == ch.CH_LBRACE or c == ch.CH_LBRACKET or c == ch.CH_LANGLE) {
                    depth += 1;
                } else if (c == ch.CH_RPAREN or c == ch.CH_RBRACE or c == ch.CH_RBRACKET or (c == ch.CH_RANGLE and !s.isArrowGT())) {
                    if (depth == 0) break;
                    depth -= 1;
                } else if (depth == 0 and (c == ch.CH_SEMI or (c == ch.CH_EQUAL and (s.pos + 1 >= s.len or s.source[s.pos + 1] != ch.CH_RANGLE)) or c == ch.CH_COMMA)) {
                    break;
                }
                if (depth == 0 and s.checkASIMember()) break;
                s.pos += 1;
            }
            prop_type = s.sliceTrimmed(type_start, s.pos);
        }

        // Capture initializer
        var init_text: []const u8 = "";
        if (s.pos < s.len and s.source[s.pos] == ch.CH_EQUAL) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
            const init_start = s.pos;
            var depth: isize = 0;
            while (s.pos < s.len) {
                if (s.skipNonCode()) continue;
                const ic = s.source[s.pos];
                if (ic == ch.CH_LPAREN or ic == ch.CH_LBRACE or ic == ch.CH_LBRACKET) {
                    depth += 1;
                } else if (ic == ch.CH_RPAREN or ic == ch.CH_RBRACE or ic == ch.CH_RBRACKET) {
                    if (depth == 0 and ic == ch.CH_RBRACE) break;
                    depth -= 1;
                } else if (depth == 0 and ic == ch.CH_SEMI) {
                    break;
                }
                if (depth == 0 and s.checkASIMember()) break;
                s.pos += 1;
            }
            init_text = s.sliceTrimmed(init_start, s.pos);
        }

        if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;

        const annotated = prop_type.len > 0;
        if (prop_type.len == 0) {
            if (init_text.len > 0) {
                const as_type = (if (ch.contains(init_text, "satisfies")) type_inf.extractSatisfiesType(init_text) else null) orelse extractAssertion(init_text);
                if (as_type) |t| {
                    prop_type = t;
                } else if (ch.startsWith(init_text, "new ")) {
                    // Constructed instance types do not depend on field mutability.
                    prop_type = try @import("semantic_context.zig").deferClassInitializer(s, init_text, false);
                } else {
                    const stripped_const = type_inf.stripTrailingAsConst(init_text);
                    const has_const_assertion = stripped_const != null;
                    const inferred_value = stripped_const orelse init_text;
                    // `as const` on an object or array literal narrows to a readonly object or tuple.
                    if (has_const_assertion and inferred_value.len >= 2 and (inferred_value[0] == '{' or inferred_value[0] == '[')) {
                        prop_type = try type_inf.indentNestedType(s.allocator, try type_inf.inferNarrowType(s.allocator, init_text, true, false, 0));
                    } else {
                        // static-readonly fields narrow, as does any readonly field holding a
                        // primitive literal: tsc types `readonly name = 'x'` as `'x'`.
                        const is_const_like = has_const_assertion or (is_readonly and (is_static or isPrimitiveLiteralText(inferred_value)));
                        prop_type = if (is_const_like or type_inf.stripTrailingAsConst(inferred_value) != null) inferLiteralType(s.allocator, inferred_value) else inferTypeFromDefault(s, inferred_value);
                        if (is_const_like and std.mem.eql(u8, prop_type, "unknown")) prop_type = inferTypeFromDefault(s, inferred_value);
                        if (std.mem.eql(u8, prop_type, "unknown") and inferred_value.len > 0 and ch.isIdentStart(inferred_value[0])) {
                            var identifier = true;
                            for (inferred_value[1..]) |byte| if (!ch.isIdentChar(byte)) {
                                identifier = false;
                                break;
                            };
                            if (identifier) prop_type = try @import("semantic_context.zig").deferClassInitializer(s, inferred_value, true);
                        }
                    }
                }
            } else {
                prop_type = "unknown";
            }
        }

        if (s.class_fields) |fields| {
            const key = if (is_static) try std.fmt.allocPrint(s.allocator, "static:{s}", .{member_name}) else member_name;
            const field_type = if (is_optional) try std.fmt.allocPrint(s.allocator, "({s}) | undefined", .{prop_type}) else prop_type;
            try fields.put(key, field_type);
        }
        const opt_mark: []const u8 = if (is_optional) "?" else "";
        const doc: []const u8 = if (s.keep_comments and !annotated and init_text.len > 0) blk: {
            const leading_comments = if (member_start_pos) |start_pos| extractLeadingComments(s, start_pos) else null;
            break :blk try type_inf.classFieldDefaultDoc(s.allocator, leading_comments, init_text, prop_type);
        } else "";
        // Direct alloc — fixed shape "<doc><prefix><name>[?]: <type>;".
        const prop_total = doc.len + mod_prefix.len + member_name.len + opt_mark.len + 2 + prop_type.len + 1;
        const prop_buf = try s.allocator.alloc(u8, prop_total);
        var pp: usize = 0;
        @memcpy(prop_buf[pp..][0..doc.len], doc);
        pp += doc.len;
        @memcpy(prop_buf[pp..][0..mod_prefix.len], mod_prefix);
        pp += mod_prefix.len;
        @memcpy(prop_buf[pp..][0..member_name.len], member_name);
        pp += member_name.len;
        @memcpy(prop_buf[pp..][0..opt_mark.len], opt_mark);
        pp += opt_mark.len;
        @memcpy(prop_buf[pp..][0..2], ": ");
        pp += 2;
        @memcpy(prop_buf[pp..][0..prop_type.len], prop_type);
        pp += prop_type.len;
        prop_buf[pp] = ';';
        try members.append(prop_buf);
    } else {
        s.skipClassMember();
    }
}

/// Extract parameter properties from constructor params
fn extractParamProperties(s: *Scanner, raw_params: []const u8, members: *std.array_list.Managed([]const u8)) !void {
    if (raw_params.len < 2) return;
    const inner = std.mem.trim(u8, raw_params[1 .. raw_params.len - 1], " \t\r\n");
    if (inner.len == 0) return;

    // Split by comma at depth 0
    var params = std.array_list.Managed([]const u8).init(s.allocator);
    defer params.deinit();
    var raw_param_texts = std.array_list.Managed([]const u8).init(s.allocator);
    defer raw_param_texts.deinit();
    var start: usize = 0;
    var depth: isize = 0;
    var angle_depth: isize = 0;
    var in_default = false;
    var in_str = false;
    var str_ch_val: u8 = 0;
    var skip_next3 = false;
    var in_block_comment = false;
    var skip_to_eol = false;
    var skip_until3: usize = 0;
    for (inner, 0..) |c, i| {
        if (i < skip_until3) continue;
        if (skip_next3) {
            skip_next3 = false;
            continue;
        }
        if (skip_to_eol) {
            if (c == '\n') skip_to_eol = false;
            continue;
        }
        if (in_block_comment) {
            if (c == '/' and i > 0 and inner[i - 1] == '*') in_block_comment = false;
            continue;
        }
        if (in_str) {
            if (c == ch.CH_BACKSLASH) {
                skip_next3 = true;
                continue;
            }
            if (c == str_ch_val) in_str = false;
            continue;
        }
        // Comments are skipped for the same reason as in buildDtsParams: prose
        // can hold an unmatched quote or a comma.
        if (c == '/' and i + 1 < inner.len) {
            if (inner[i + 1] == '*') {
                in_block_comment = true;
                continue;
            }
            if (inner[i + 1] == '/') {
                skip_to_eol = true;
                continue;
            }
        }
        if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE or c == ch.CH_BACKTICK) {
            in_str = true;
            str_ch_val = c;
            continue;
        }
        if (c == ch.CH_LPAREN or c == ch.CH_LBRACE or c == ch.CH_LBRACKET) {
            depth += 1;
        } else if (c == ch.CH_RPAREN or c == ch.CH_RBRACE or c == ch.CH_RBRACKET) {
            if (depth > 0) depth -= 1;
        } else if (c == ch.CH_LANGLE) {
            if (!in_default) {
                angle_depth += 1;
            } else if (depth == 0) {
                if (findDefaultGenericClose(inner, i)) |close| {
                    skip_until3 = close + 1;
                }
            }
        } else if (c == ch.CH_RANGLE and !(i > 0 and inner[i - 1] == ch.CH_EQUAL)) {
            if (!in_default and angle_depth > 0) angle_depth -= 1;
        } else if (c == ch.CH_EQUAL and depth == 0 and angle_depth == 0 and !in_default and
            (i + 1 >= inner.len or (inner[i + 1] != ch.CH_RANGLE and inner[i + 1] != ch.CH_EQUAL)))
        {
            in_default = true;
        } else if (c == ch.CH_COMMA and depth == 0 and angle_depth == 0) {
            try raw_param_texts.append(inner[start..i]);
            try params.append(stripParamComments(s, std.mem.trim(u8, inner[start..i], " \t\r\n")));
            start = i + 1;
            in_default = false;
        }
    }
    try raw_param_texts.append(inner[start..]);
    try params.append(stripParamComments(s, std.mem.trim(u8, inner[start..], " \t\r\n")));

    for (params.items, raw_param_texts.items) |param, raw_param| {
        if (param.len == 0) continue;
        var p = if (param[0] == '@') stripLeadingParamDecorators(param) else param;
        if (p.len == 0) continue;

        // First-byte fast-fail — only constructor params starting with 'p', 'r',
        // or 'o' can carry a parameter property modifier.
        const first = p[0];
        if (first != 'p' and first != 'r' and first != 'o') continue;

        var has_public = false;
        var has_protected = false;
        var has_private = false;
        var has_readonly = false;
        var has_override = false;

        while (p.len > 0) {
            const c0 = p[0];
            if (c0 != 'p' and c0 != 'r' and c0 != 'o') break;
            const mod_len: usize = if (ch.startsWith(p, "public") and p.len > 6 and !ch.isIdentChar(p[6]))
                6
            else if (ch.startsWith(p, "protected") and p.len > 9 and !ch.isIdentChar(p[9]))
                9
            else if (ch.startsWith(p, "private") and p.len > 7 and !ch.isIdentChar(p[7]))
                7
            else if (ch.startsWith(p, "readonly") and p.len > 8 and !ch.isIdentChar(p[8]))
                8
            else if (ch.startsWith(p, "override") and p.len > 8 and !ch.isIdentChar(p[8]))
                8
            else
                break;
            const rest = std.mem.trimStart(u8, p[mod_len..], " \t\r\n");
            // Parameter named `public`, `readonly`, etc. is not a modifier.
            if (rest.len == 0 or rest[0] == ':' or rest[0] == '=' or rest[0] == ',' or rest[0] == '?') break;
            switch (mod_len) {
                6 => has_public = true,
                9 => has_protected = true,
                7 => has_private = true,
                8 => if (c0 == 'r') {
                    has_readonly = true;
                } else {
                    has_override = true;
                },
                else => unreachable,
            }
            p = rest;
        }

        if (!has_public and !has_protected and !has_private and !has_readonly and !has_override) continue;
        if (has_private) {
            var name_end: usize = 0;
            while (name_end < p.len and ch.isIdentChar(p[name_end])) name_end += 1;
            try members.append(try std.fmt.allocPrint(s.allocator, "  private {s};", .{p[0..name_end]}));
            continue;
        }

        // Compute total mod_text length up front — at most 3 modifier tokens
        // are possible (public/protected, readonly) plus separators. Direct
        // alloc avoids the ArrayList init + per-modifier append + toOwnedSlice
        // cost the previous code paid for every parameter property.
        var dts_param = buildSingleDtsParam(s, p);
        // A default makes the PARAMETER optional, never the property: the
        // initializer always assigns it, so TypeScript declares it required.
        if (hasTopLevelDefault(p)) {
            var name_end: usize = 0;
            while (name_end < p.len and p[name_end] != '?' and p[name_end] != ':' and p[name_end] != '=') name_end += 1;
            const source_optional = name_end < p.len and p[name_end] == '?';
            if (!source_optional) {
                if (ch.indexOf(dts_param, "?:", 0)) |q| {
                    var ident = true;
                    for (dts_param[0..q]) |nc| {
                        if (!ch.isIdentChar(nc)) {
                            ident = false;
                            break;
                        }
                    }
                    if (ident and q > 0) {
                        {
                            const fixed = try s.allocator.alloc(u8, dts_param.len - 1);
                            @memcpy(fixed[0..q], dts_param[0..q]);
                            @memcpy(fixed[q..], dts_param[q + 1 ..]);
                            dts_param = fixed;
                        }
                    }
                }
            }
        }
        // An unannotated `public x = 1` documents its initializer on the field.
        var doc: []const u8 = "";
        if (s.keep_comments) {
            var name_end: usize = 0;
            while (name_end < p.len and p[name_end] != '?' and p[name_end] != ':' and p[name_end] != '=') name_end += 1;
            if (name_end < p.len and p[name_end] == '=') {
                const initializer = p[name_end + 1 ..];
                doc = try type_inf.classFieldDefaultDoc(s.allocator, try type_inf.leadingSourceComments(s.allocator, raw_param), initializer, inferTypeFromDefault(s, initializer));
            }
        }
        const pub_token: []const u8 = if (has_public) "public" else "";
        const prot_token: []const u8 = if (has_protected) "protected" else "";
        const ro_token: []const u8 = if (has_readonly) "readonly" else "";
        const num_mods: usize = @as(usize, if (has_public) 1 else 0) +
            @as(usize, if (has_protected) 1 else 0) +
            @as(usize, if (has_readonly) 1 else 0);
        const mod_text_len = pub_token.len + prot_token.len + ro_token.len +
            (if (num_mods > 0) num_mods else 0); // separators + trailing space when any modifier present

        const m_total = doc.len + 2 + mod_text_len + dts_param.len + 1;
        const mbuf = try s.allocator.alloc(u8, m_total);
        var mp: usize = 0;
        @memcpy(mbuf[mp..][0..doc.len], doc);
        mp += doc.len;
        mbuf[mp] = ' ';
        mp += 1;
        mbuf[mp] = ' ';
        mp += 1;
        var first_mod = true;
        if (has_public) {
            @memcpy(mbuf[mp..][0..pub_token.len], pub_token);
            mp += pub_token.len;
            first_mod = false;
        }
        if (has_protected) {
            if (!first_mod) {
                mbuf[mp] = ' ';
                mp += 1;
            }
            @memcpy(mbuf[mp..][0..prot_token.len], prot_token);
            mp += prot_token.len;
            first_mod = false;
        }
        if (has_readonly) {
            if (!first_mod) {
                mbuf[mp] = ' ';
                mp += 1;
            }
            @memcpy(mbuf[mp..][0..ro_token.len], ro_token);
            mp += ro_token.len;
        }
        if (num_mods > 0) {
            mbuf[mp] = ' ';
            mp += 1;
        }
        @memcpy(mbuf[mp..][0..dts_param.len], dts_param);
        mp += dts_param.len;
        mbuf[mp] = ';';
        mp += 1;
        try members.append(mbuf[0..mp]);
    }
}

// ========================================================================
// Module/Namespace extraction
// ========================================================================

/// Extract module/namespace declaration
pub fn extractModule(s: *Scanner, decl_start: usize, is_exported: bool, keyword: []const u8) Declaration {
    s.pos += keyword.len;
    s.skipWhitespaceAndComments();

    var name: []const u8 = "";
    if (s.pos >= s.len) return .{
        .kind = .module_decl,
        .name = name,
        .text = "",
        .is_exported = is_exported,
        .start = decl_start,
        .end = s.pos,
    };
    const c = s.source[s.pos];
    if (c == ch.CH_SQUOTE or c == ch.CH_DQUOTE) {
        const quote_start = s.pos;
        s.skipString(c);
        name = s.source[quote_start..s.pos];
    } else {
        name = s.readIdent();
        while (s.pos < s.len and s.source[s.pos] == ch.CH_DOT) {
            s.pos += 1;
            const next_ident = s.readIdent();
            const new_name = s.allocator.alloc(u8, name.len + 1 + next_ident.len) catch break;
            @memcpy(new_name[0..name.len], name);
            new_name[name.len] = '.';
            @memcpy(new_name[name.len + 1 ..], next_ident);
            name = new_name;
        }
    }

    s.skipWhitespaceAndComments();
    const is_ambient = name.len > 0 and (name[0] == '\'' or name[0] == '"');
    const has_body = s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE;
    const is_shorthand_ambient = is_ambient and !has_body;
    const body = if (has_body)
        buildNamespaceBodyDts(s, "  ", name, @import("semantic_context.zig").namespaceHeaderIsAmbient(s, decl_start, s.pos))
    else if (is_shorthand_ambient) blk: {
        if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
        break :blk ";";
    } else "{}";

    // Direct alloc — fixed-shape "[export ]declare <keyword> <name>[ <body> | ;]".
    const export_prefix: []const u8 = if (is_exported) "export " else "";
    const declare_kw = "declare ";
    const space_len: usize = if (is_shorthand_ambient) 0 else 1;
    const total = export_prefix.len + declare_kw.len + keyword.len + 1 + name.len + space_len + body.len;
    const text = blk: {
        const buf = s.allocator.alloc(u8, total) catch break :blk @as([]const u8, "");
        var tp: usize = 0;
        @memcpy(buf[tp..][0..export_prefix.len], export_prefix);
        tp += export_prefix.len;
        @memcpy(buf[tp..][0..declare_kw.len], declare_kw);
        tp += declare_kw.len;
        @memcpy(buf[tp..][0..keyword.len], keyword);
        tp += keyword.len;
        buf[tp] = ' ';
        tp += 1;
        @memcpy(buf[tp..][0..name.len], name);
        tp += name.len;
        if (!is_shorthand_ambient) {
            buf[tp] = ' ';
            tp += 1;
        }
        @memcpy(buf[tp..][0..body.len], body);
        tp += body.len;
        break :blk @as([]const u8, buf);
    };

    const comments = extractLeadingComments(s, decl_start);

    return .{
        .kind = .module_decl,
        .name = name,
        .text = text,
        .is_exported = is_exported,
        .source_module = if (is_ambient and name.len > 2) name[1 .. name.len - 1] else "",
        .module_form = if (is_ambient) .quoted else if (std.mem.eql(u8, keyword, "namespace")) .namespace else .identifier,
        .leading_comments = comments,
        .start = decl_start,
        .end = s.pos,
    };
}

/// Build DTS text for namespace/module body by processing inner declarations
pub fn buildNamespaceBodyDts(s: *Scanner, indent: []const u8, name: []const u8, ambient: bool) []const u8 {
    if (s.pos >= s.len or s.source[s.pos] != ch.CH_LBRACE) return "{}";
    const previous_namespace = s.constructor_namespace;
    @import("semantic_context.zig").enterConstructorNamespace(s, name, ambient) catch |err| {
        s.pending_error = err;
        s.pos = s.len;
        return "{}";
    };
    defer s.constructor_namespace = previous_namespace;
    s.pos += 1; // skip {

    var lines = std.array_list.Managed([]const u8).init(s.allocator);
    lines.ensureTotalCapacity(16) catch {};
    var ns_enum_constants = types.KeyConstants.init(s.allocator);
    defer ns_enum_constants.deinit();

    while (s.pos < s.len) {
        s.skipWhitespaceAndComments();
        if (s.pos >= s.len) break;
        if (s.source[s.pos] == ch.CH_RBRACE) {
            s.pos += 1;
            break;
        }
        if (s.source[s.pos] == ch.CH_SEMI) {
            s.pos += 1;
            continue;
        }

        const member_start = s.pos;
        // First-byte gate for "export"/"declare" — avoids running matchWord on
        // every byte that can't possibly start either keyword.
        var has_export = false;
        var has_declare = false;
        if (s.pos < s.len and s.source[s.pos] == 'e' and s.matchWord("export")) {
            has_export = true;
            s.pos += 6;
            s.skipWhitespaceAndComments();
        }
        if (s.pos < s.len and s.source[s.pos] == 'd' and s.matchWord("declare")) {
            has_declare = true;
            s.pos += 7;
            s.skipWhitespaceAndComments();
        }

        const prefix: []const u8 = if (has_export) "export " else "";

        // First-byte gate: only check `function`/`async function` when the next
        // byte could start either. Saves matchWord on every other dispatch path.
        const dispatch_byte: u8 = if (s.pos < s.len) s.source[s.pos] else 0;
        if ((dispatch_byte == 'f' and s.matchWord("function")) or
            (dispatch_byte == 'a' and s.matchWord("async") and s.peekAfterKeyword("async", "function")))
        {
            var is_async = false;
            if (dispatch_byte == 'a' and s.matchWord("async")) {
                is_async = true;
                s.pos += 5;
                s.skipWhitespaceAndComments();
            }
            s.pos += 8; // function
            s.skipWhitespaceAndComments();
            const is_gen = s.pos < s.len and s.source[s.pos] == ch.CH_STAR;
            if (is_gen) {
                s.pos += 1;
                s.skipWhitespaceAndComments();
            }
            const fname = s.readIdent();
            s.skipWhitespaceAndComments();
            const generics = extractGenerics(s);
            s.skipWhitespaceAndComments();
            const raw_params = extractParamList(s);
            s.skipWhitespaceAndComments();
            var ret_type = extractReturnType(s);
            const has_explicit_ret = ret_type.len > 0;
            if (!has_explicit_ret) {
                if (is_async and is_gen) ret_type = "AsyncGenerator<unknown, void, unknown>" else if (is_gen) ret_type = "Generator<unknown, void, unknown>" else ret_type = if (is_async) "Promise<void>" else "void";
            }
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
                const fn_body_start = s.pos;
                _ = s.findMatchingClose(ch.CH_LBRACE, ch.CH_RBRACE);
                if (!has_explicit_ret and is_gen) {
                    ret_type = type_inf.inferGeneratorBodyReturnTypeGeneric(s.allocator, s.source[fn_body_start..s.pos], raw_params, is_async, 0, s, generics) catch |err| blk: {
                        s.pending_error = err;
                        break :blk ret_type;
                    };
                }
            } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                s.pos += 1;
            }
            const dts_params = buildDtsParams(s, raw_params);
            // Direct alloc — fixed shape "<indent><prefix>function <name><generics><params>: <ret>;".
            const fn_kw = "function ";
            const colon_sep = ": ";
            const fn_total = indent.len + prefix.len + fn_kw.len + fname.len +
                generics.len + dts_params.len + colon_sep.len + ret_type.len + 1;
            const fn_buf = s.allocator.alloc(u8, fn_total) catch continue;
            var fp: usize = 0;
            @memcpy(fn_buf[fp..][0..indent.len], indent);
            fp += indent.len;
            @memcpy(fn_buf[fp..][0..prefix.len], prefix);
            fp += prefix.len;
            @memcpy(fn_buf[fp..][0..fn_kw.len], fn_kw);
            fp += fn_kw.len;
            @memcpy(fn_buf[fp..][0..fname.len], fname);
            fp += fname.len;
            @memcpy(fn_buf[fp..][0..generics.len], generics);
            fp += generics.len;
            @memcpy(fn_buf[fp..][0..dts_params.len], dts_params);
            fp += dts_params.len;
            @memcpy(fn_buf[fp..][0..colon_sep.len], colon_sep);
            fp += colon_sep.len;
            @memcpy(fn_buf[fp..][0..ret_type.len], ret_type);
            fp += ret_type.len;
            fn_buf[fp] = ';';
            lines.append(fn_buf) catch {};
        } else if (s.matchWord("const") or s.matchWord("let") or s.matchWord("var") or (s.matchWord("using") and s.isUsingBinding()) or (s.matchWord("await") and s.isAwaitUsingBinding())) {
            var kw: []const u8 = "const";
            if (s.matchWord("await")) {
                s.pos += 5;
                s.skipWhitespaceAndComments();
                s.pos += 5; // using
            } else if (s.matchWord("using")) {
                s.pos += 5;
            } else {
                kw = switch (s.source[s.pos]) {
                    'c' => "const",
                    'l' => "let",
                    else => "var",
                };
                s.pos += kw.len;
            }
            s.skipWhitespaceAndComments();

            // Check for const enum
            if (kw[0] == 'c' and s.matchWord("enum")) {
                s.pos += 4;
                s.skipWhitespaceAndComments();
                const ce_name = s.readIdent();
                s.skipWhitespaceAndComments();
                const raw_ce_body = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) s.extractBraceBlock() else "{}";
                const ce_body = if (!ambient and !has_declare and raw_ce_body.len > 2)
                    (@import("enum_declarations.zig").lowerEnumBody(s.allocator, raw_ce_body, ce_name, &ns_enum_constants) catch raw_ce_body)
                else
                    raw_ce_body;
                const ce_kw = "const enum ";
                const ce_total = indent.len + prefix.len + ce_kw.len + ce_name.len + 1 + ce_body.len;
                const ce_buf = s.allocator.alloc(u8, ce_total) catch continue;
                var cp: usize = 0;
                @memcpy(ce_buf[cp..][0..indent.len], indent);
                cp += indent.len;
                @memcpy(ce_buf[cp..][0..prefix.len], prefix);
                cp += prefix.len;
                @memcpy(ce_buf[cp..][0..ce_kw.len], ce_kw);
                cp += ce_kw.len;
                @memcpy(ce_buf[cp..][0..ce_name.len], ce_name);
                cp += ce_name.len;
                ce_buf[cp] = ' ';
                cp += 1;
                @memcpy(ce_buf[cp..][0..ce_body.len], ce_body);
                cp += ce_body.len;
                lines.append(ce_buf) catch {};
                continue;
            }

            while (s.pos < s.len) {
                s.skipWhitespaceAndComments();
                const vname = s.readIdent();
                @import("semantic_context.zig").registerNamespaceConstructorBinding(s, vname, .value, has_export) catch |err| {
                    s.pending_error = err;
                    s.pos = s.len;
                    return "{}";
                };
                if (vname.len == 0) {
                    s.skipToStatementEndInBlock();
                    break;
                }
                s.skipWhitespaceAndComments();
                var vtype: []const u8 = "";
                if (s.pos < s.len and s.source[s.pos] == ch.CH_COLON) {
                    s.pos += 1;
                    s.skipWhitespaceAndComments();
                    const ts = s.pos;
                    var depth: isize = 0;
                    while (s.pos < s.len) {
                        if (s.skipNonCode()) continue;
                        const tc = s.source[s.pos];
                        if (tc == ch.CH_LPAREN or tc == ch.CH_LBRACE or tc == ch.CH_LBRACKET or tc == ch.CH_LANGLE) {
                            depth += 1;
                        } else if (tc == ch.CH_RBRACE and depth == 0) {
                            break; // closes the namespace: `{ export const x = 1 }`
                        } else if (tc == ch.CH_RPAREN or tc == ch.CH_RBRACE or tc == ch.CH_RBRACKET or (tc == ch.CH_RANGLE and !s.isArrowGT())) {
                            depth -= 1;
                        } else if (depth == 0 and ((tc == ch.CH_EQUAL and !(s.pos + 1 < s.len and s.source[s.pos + 1] == ch.CH_RANGLE)) or tc == ch.CH_SEMI or tc == ch.CH_COMMA)) {
                            break;
                        }
                        if (depth == 0 and s.checkASITopLevel()) break;
                        s.pos += 1;
                    }
                    vtype = s.sliceTrimmed(ts, s.pos);
                }
                if (vtype.len > 0) {
                    if (s.constructor_namespace) |index| s.constructor_namespaces.items[index].annotated_values.put(vname, {}) catch |err| {
                        s.pending_error = err;
                        s.pos = s.len;
                        return "{}";
                    };
                }
                var init_text: []const u8 = "";
                if (s.pos < s.len and s.source[s.pos] == ch.CH_EQUAL) {
                    s.pos += 1;
                    s.skipWhitespaceAndComments();
                    const is2 = s.pos;
                    var depth: isize = 0;
                    while (s.pos < s.len) {
                        if (s.skipNonCode()) continue;
                        const ic = s.source[s.pos];
                        if (ic == ch.CH_LPAREN or ic == ch.CH_LBRACE or ic == ch.CH_LBRACKET or ic == ch.CH_LANGLE) {
                            depth += 1;
                        } else if (ic == ch.CH_RBRACE and depth == 0) {
                            break; // closes the namespace: `{ export const x = 1 }`
                        } else if (ic == ch.CH_RPAREN or ic == ch.CH_RBRACE or ic == ch.CH_RBRACKET or (ic == ch.CH_RANGLE and !s.isArrowGT())) {
                            depth -= 1;
                        } else if (depth == 0 and (ic == ch.CH_SEMI or ic == ch.CH_COMMA)) {
                            break;
                        }
                        if (depth == 0 and s.checkASITopLevel()) break;
                        s.pos += 1;
                    }
                    init_text = s.sliceTrimmed(is2, s.pos);
                }
                const has_more = s.pos < s.len and s.source[s.pos] == ch.CH_COMMA;
                if (has_more) {
                    s.pos += 1;
                } else if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) {
                    s.pos += 1;
                }

                if (vtype.len == 0 and init_text.len > 0) {
                    const as_type = (if (ch.contains(init_text, "satisfies")) type_inf.extractSatisfiesType(init_text) else null) orelse extractAssertion(init_text);
                    if (as_type) |t| {
                        vtype = t;
                    } else if (kw[0] == 'c') {
                        vtype = inferLiteralType(s.allocator, init_text);
                        if (std.mem.eql(u8, vtype, "unknown")) vtype = inferTypeFromDefault(s, init_text);
                    } else {
                        vtype = inferTypeFromDefault(s, init_text);
                    }
                }
                if (vtype.len == 0) vtype = "unknown";

                // Direct alloc — fixed shape "<indent><prefix><kw> <name>: <type>;".
                const var_total = indent.len + prefix.len + kw.len + 1 + vname.len + 2 + vtype.len + 1;
                const var_buf = s.allocator.alloc(u8, var_total) catch break;
                var vp: usize = 0;
                @memcpy(var_buf[vp..][0..indent.len], indent);
                vp += indent.len;
                @memcpy(var_buf[vp..][0..prefix.len], prefix);
                vp += prefix.len;
                @memcpy(var_buf[vp..][0..kw.len], kw);
                vp += kw.len;
                var_buf[vp] = ' ';
                vp += 1;
                @memcpy(var_buf[vp..][0..vname.len], vname);
                vp += vname.len;
                @memcpy(var_buf[vp..][0..2], ": ");
                vp += 2;
                @memcpy(var_buf[vp..][0..vtype.len], vtype);
                vp += vtype.len;
                var_buf[vp] = ';';
                lines.append(var_buf) catch {};
                if (!has_more) break;
            }
        } else if (s.matchWord("interface")) {
            s.pos += 9;
            s.skipWhitespaceAndComments();
            const iname = s.readIdent();
            s.skipWhitespaceAndComments();
            const generics = extractGenerics(s);
            s.skipWhitespaceAndComments();
            // The clause is stored without the keyword and emitted as
            // " extends <clause>". Slicing from the keyword instead kept its
            // trailing whitespace but not a leading one, fusing the name and
            // the keyword (`interface Fooextends Bar  {}`, #3103). Depth is
            // tracked so a `{` inside type arguments (`extends Foo<{ a: 1 }>`)
            // does not end the clause early.
            var ext: []const u8 = "";
            if (s.matchWord("extends")) {
                s.pos += 7;
                s.skipWhitespaceAndComments();
                const ext_start = s.pos;
                var ext_depth: isize = 0;
                while (s.pos < s.len) {
                    if (s.skipNonCode()) continue;
                    const ec = s.source[s.pos];
                    if (ec == ch.CH_LANGLE or ec == ch.CH_LPAREN or ec == ch.CH_LBRACKET) {
                        ext_depth += 1;
                    } else if ((ec == ch.CH_RANGLE and !s.isArrowGT()) or ec == ch.CH_RPAREN or ec == ch.CH_RBRACKET) {
                        ext_depth -= 1;
                    } else if (ec == ch.CH_LBRACE) {
                        if (ext_depth <= 0) break;
                        ext_depth += 1;
                    } else if (ec == ch.CH_RBRACE) {
                        ext_depth -= 1;
                    }
                    s.pos += 1;
                }
                ext = s.sliceTrimmed(ext_start, s.pos);
            }
            const ext_kw: []const u8 = if (ext.len > 0) " extends " else "";
            const body = cleanBraceBlock(s, s.extractBraceBlock());
            // Direct alloc — fixed shape "<indent><prefix>interface <name><gen>[ extends <ext>] <body>".
            const if_kw = "interface ";
            const if_total = indent.len + prefix.len + if_kw.len + iname.len +
                generics.len + ext_kw.len + ext.len + 1 + body.len;
            const if_buf = s.allocator.alloc(u8, if_total) catch continue;
            var ifp: usize = 0;
            @memcpy(if_buf[ifp..][0..indent.len], indent);
            ifp += indent.len;
            @memcpy(if_buf[ifp..][0..prefix.len], prefix);
            ifp += prefix.len;
            @memcpy(if_buf[ifp..][0..if_kw.len], if_kw);
            ifp += if_kw.len;
            @memcpy(if_buf[ifp..][0..iname.len], iname);
            ifp += iname.len;
            @memcpy(if_buf[ifp..][0..generics.len], generics);
            ifp += generics.len;
            @memcpy(if_buf[ifp..][0..ext_kw.len], ext_kw);
            ifp += ext_kw.len;
            @memcpy(if_buf[ifp..][0..ext.len], ext);
            ifp += ext.len;
            if_buf[ifp] = ' ';
            ifp += 1;
            @memcpy(if_buf[ifp..][0..body.len], body);
            ifp += body.len;
            lines.append(if_buf) catch {};
        } else if (s.matchWord("type")) {
            const type_start = s.pos;
            s.pos += 4;
            s.skipWhitespaceAndComments();
            if (has_export and s.pos < s.len and (s.source[s.pos] == ch.CH_LBRACE or s.source[s.pos] == ch.CH_STAR)) {
                s.skipToStatementEndInBlock();
                var reexp_text = s.sliceTrimmed(type_start, s.pos);
                if (reexp_text.len > 0 and reexp_text[reexp_text.len - 1] == ';') reexp_text = reexp_text[0 .. reexp_text.len - 1];
                if (reexp_text.len > 0) {
                    const line = std.fmt.allocPrint(s.allocator, "{s}export {s};", .{ indent, reexp_text }) catch continue;
                    lines.append(line) catch {};
                }
                continue;
            }
            const tname = s.readIdent();
            s.skipWhitespaceAndComments();
            const generics = extractGenerics(s);
            s.skipWhitespaceAndComments();
            if (s.pos < s.len and s.source[s.pos] == ch.CH_EQUAL) {
                s.pos += 1;
                s.skipWhitespaceAndComments();
                const ts = s.pos;
                var depth: isize = 0;
                while (s.pos < s.len) {
                    if (s.skipNonCode()) continue;
                    const tc = s.source[s.pos];
                    if (tc == ch.CH_LPAREN or tc == ch.CH_LBRACE or tc == ch.CH_LBRACKET or tc == ch.CH_LANGLE) {
                        depth += 1;
                    } else if (tc == ch.CH_RBRACE and depth == 0) {
                        break; // closes the namespace: `{ export const x = 1 }`
                    } else if (tc == ch.CH_RPAREN or tc == ch.CH_RBRACE or tc == ch.CH_RBRACKET or (tc == ch.CH_RANGLE and !s.isArrowGT())) {
                        depth -= 1;
                    } else if (depth == 0 and tc == ch.CH_SEMI) {
                        break;
                    }
                    if (depth == 0 and s.checkASITopLevel()) break;
                    s.pos += 1;
                }
                const type_body = s.sliceTrimmed(ts, s.pos);
                if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
                // Direct alloc — fixed shape "<indent><prefix>type <name><gen> = <body>".
                const ty_kw = "type ";
                const eq_sep = " = ";
                const ty_total = indent.len + prefix.len + ty_kw.len + tname.len +
                    generics.len + eq_sep.len + type_body.len;
                const ty_buf = s.allocator.alloc(u8, ty_total) catch continue;
                var typ: usize = 0;
                @memcpy(ty_buf[typ..][0..indent.len], indent);
                typ += indent.len;
                @memcpy(ty_buf[typ..][0..prefix.len], prefix);
                typ += prefix.len;
                @memcpy(ty_buf[typ..][0..ty_kw.len], ty_kw);
                typ += ty_kw.len;
                @memcpy(ty_buf[typ..][0..tname.len], tname);
                typ += tname.len;
                @memcpy(ty_buf[typ..][0..generics.len], generics);
                typ += generics.len;
                @memcpy(ty_buf[typ..][0..eq_sep.len], eq_sep);
                typ += eq_sep.len;
                @memcpy(ty_buf[typ..][0..type_body.len], type_body);
                typ += type_body.len;
                lines.append(ty_buf) catch {};
            }
        } else if (s.matchWord("enum")) {
            // Handle enum inside namespace
            s.pos += 4; // enum
            s.skipWhitespaceAndComments();
            const ename = s.readIdent();
            s.skipWhitespaceAndComments();
            const raw_ebody = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) s.extractBraceBlock() else "{}";
            const ebody = if (!ambient and !has_declare and raw_ebody.len > 2)
                (@import("enum_declarations.zig").lowerEnumBody(s.allocator, raw_ebody, ename, &ns_enum_constants) catch raw_ebody)
            else
                raw_ebody;
            // Direct alloc — fixed shape "<indent><prefix>enum <name> <body>".
            const en_kw = "enum ";
            const en_total = indent.len + prefix.len + en_kw.len + ename.len + 1 + ebody.len;
            const en_buf = s.allocator.alloc(u8, en_total) catch continue;
            var ep: usize = 0;
            @memcpy(en_buf[ep..][0..indent.len], indent);
            ep += indent.len;
            @memcpy(en_buf[ep..][0..prefix.len], prefix);
            ep += prefix.len;
            @memcpy(en_buf[ep..][0..en_kw.len], en_kw);
            ep += en_kw.len;
            @memcpy(en_buf[ep..][0..ename.len], ename);
            ep += ename.len;
            en_buf[ep] = ' ';
            ep += 1;
            @memcpy(en_buf[ep..][0..ebody.len], ebody);
            ep += ebody.len;
            lines.append(en_buf) catch {};
        } else if (s.matchWord("namespace") or s.matchWord("module")) {
            // First-char dispatch — previously matchWord ran twice more.
            const ns_kw: []const u8 = if (s.source[s.pos] == 'n') "namespace" else "module";
            s.pos += ns_kw.len;
            s.skipWhitespaceAndComments();
            const ns_name_start = s.pos;
            const ns_first = s.readIdent();
            var ns_name_end = s.pos;
            while (true) {
                const dot_saved = s.pos;
                s.skipWhitespaceAndComments();
                if (s.pos < s.len and s.source[s.pos] == ch.CH_DOT) {
                    s.pos += 1;
                    s.skipWhitespaceAndComments();
                    const seg = s.readIdent();
                    if (seg.len > 0) {
                        ns_name_end = s.pos;
                        continue;
                    }
                }
                s.pos = dot_saved;
                break;
            }
            const ns_name = if (ns_first.len > 0) s.source[ns_name_start..ns_name_end] else ns_first;
            @import("semantic_context.zig").registerNamespaceConstructorBinding(s, ns_first, .namespace, has_export) catch |err| {
                s.pending_error = err;
                s.pos = s.len;
                return "{}";
            };
            s.skipWhitespaceAndComments();
            // Use same indent level for nested namespace body (matches TS behavior)
            const ns_body = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) buildNamespaceBodyDts(s, indent, ns_name, @import("semantic_context.zig").namespaceHeaderIsAmbient(s, member_start, s.pos)) else "{}";
            // Direct alloc — fixed shape "<indent><prefix><ns_kw> <name> <body>".
            const ns_total = indent.len + prefix.len + ns_kw.len + 1 + ns_name.len + 1 + ns_body.len;
            const ns_buf = s.allocator.alloc(u8, ns_total) catch continue;
            var nsp: usize = 0;
            @memcpy(ns_buf[nsp..][0..indent.len], indent);
            nsp += indent.len;
            @memcpy(ns_buf[nsp..][0..prefix.len], prefix);
            nsp += prefix.len;
            @memcpy(ns_buf[nsp..][0..ns_kw.len], ns_kw);
            nsp += ns_kw.len;
            ns_buf[nsp] = ' ';
            nsp += 1;
            @memcpy(ns_buf[nsp..][0..ns_name.len], ns_name);
            nsp += ns_name.len;
            ns_buf[nsp] = ' ';
            nsp += 1;
            @memcpy(ns_buf[nsp..][0..ns_body.len], ns_body);
            nsp += ns_body.len;
            lines.append(ns_buf) catch {};
        } else if (s.matchWord("class") or s.matchWord("abstract")) {
            // Handle class inside namespace
            var is_abs = false;
            if (s.matchWord("abstract")) {
                is_abs = true;
                s.pos += 8;
                s.skipWhitespaceAndComments();
            }
            if (s.matchWord("class")) {
                s.pos += 5;
                s.skipWhitespaceAndComments();
                const cname = s.readIdent();
                s.skipWhitespaceAndComments();
                const cgen = extractGenerics(s);
                s.skipWhitespaceAndComments();
                const h_start = s.pos;
                var h_angle: isize = 0;
                var h_paren: isize = 0;
                var h_bracket: isize = 0;
                var h_brace: isize = 0;
                while (s.pos < s.len) {
                    if (s.skipNonCode()) continue;
                    const tc = s.source[s.pos];
                    if (tc == ch.CH_LANGLE) {
                        h_angle += 1;
                    } else if (tc == ch.CH_RANGLE and !s.isArrowGT() and h_angle > 0) {
                        h_angle -= 1;
                    } else if (tc == ch.CH_LPAREN) {
                        h_paren += 1;
                    } else if (tc == ch.CH_RPAREN and h_paren > 0) {
                        h_paren -= 1;
                    } else if (tc == ch.CH_LBRACKET) {
                        h_bracket += 1;
                    } else if (tc == ch.CH_RBRACKET and h_bracket > 0) {
                        h_bracket -= 1;
                    } else if (tc == ch.CH_LBRACE) {
                        if (h_angle == 0 and h_paren == 0 and h_bracket == 0 and h_brace == 0) break;
                        h_brace += 1;
                    } else if (tc == ch.CH_RBRACE and h_brace > 0) {
                        h_brace -= 1;
                    }
                    s.pos += 1;
                }
                const heritage = s.sliceTrimmed(h_start, s.pos);
                s.skipWhitespaceAndComments();
                @import("semantic_context.zig").registerNamespaceConstructorBinding(s, cname, .nominal_class, has_export) catch |err| {
                    s.pending_error = err;
                    s.pos = s.len;
                    return "{}";
                };
                const cbody = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) buildClassBodyDts(s, cname) else "{}";
                // Direct alloc — "<indent><prefix>[abstract ]class <name><gen>[ <heritage>] <body>".
                const abs_kw: []const u8 = if (is_abs) "abstract " else "";
                const cl_kw = "class ";
                const h_pad: usize = if (heritage.len > 0) 1 + heritage.len else 0;
                const cl_total = indent.len + prefix.len + abs_kw.len + cl_kw.len +
                    cname.len + cgen.len + h_pad + 1 + cbody.len;
                const cl_buf = s.allocator.alloc(u8, cl_total) catch continue;
                var cp: usize = 0;
                @memcpy(cl_buf[cp..][0..indent.len], indent);
                cp += indent.len;
                @memcpy(cl_buf[cp..][0..prefix.len], prefix);
                cp += prefix.len;
                @memcpy(cl_buf[cp..][0..abs_kw.len], abs_kw);
                cp += abs_kw.len;
                @memcpy(cl_buf[cp..][0..cl_kw.len], cl_kw);
                cp += cl_kw.len;
                @memcpy(cl_buf[cp..][0..cname.len], cname);
                cp += cname.len;
                @memcpy(cl_buf[cp..][0..cgen.len], cgen);
                cp += cgen.len;
                if (heritage.len > 0) {
                    cl_buf[cp] = ' ';
                    cp += 1;
                    @memcpy(cl_buf[cp..][0..heritage.len], heritage);
                    cp += heritage.len;
                }
                cl_buf[cp] = ' ';
                cp += 1;
                @memcpy(cl_buf[cp..][0..cbody.len], cbody);
                cp += cbody.len;
                lines.append(cl_buf) catch {};
            } else {
                s.skipToStatementEndInBlock();
            }
        } else if (has_export and s.matchWord("default")) {
            s.pos += 7;
            s.skipWhitespaceAndComments();
            const def_start = s.pos;
            s.skipToStatementEndInBlock();
            var def_text = s.sliceTrimmed(def_start, s.pos);
            if (def_text.len > 0 and def_text[def_text.len - 1] == ';') def_text = def_text[0 .. def_text.len - 1];
            if (def_text.len > 0) {
                // Direct alloc — fixed shape "<indent>export default <text>;".
                const def_kw = "export default ";
                const def_total = indent.len + def_kw.len + def_text.len + 1;
                const def_buf = s.allocator.alloc(u8, def_total) catch continue;
                var dp: usize = 0;
                @memcpy(def_buf[dp..][0..indent.len], indent);
                dp += indent.len;
                @memcpy(def_buf[dp..][0..def_kw.len], def_kw);
                dp += def_kw.len;
                @memcpy(def_buf[dp..][0..def_text.len], def_text);
                dp += def_text.len;
                def_buf[dp] = ';';
                lines.append(def_buf) catch {};
            }
        } else if (!has_export and s.matchWord("import")) {
            const imp_start = s.pos;
            s.skipToStatementEndInBlock();
            var imp_text = s.sliceTrimmed(imp_start, s.pos);
            if (imp_text.len > 0 and imp_text[imp_text.len - 1] == ';') imp_text = imp_text[0 .. imp_text.len - 1];
            if (imp_text.len > 0) {
                const line = std.fmt.allocPrint(s.allocator, "{s}{s};", .{ indent, imp_text }) catch continue;
                lines.append(line) catch {};
            }
        } else if (has_export and s.pos < s.len and (s.source[s.pos] == ch.CH_LBRACE or s.source[s.pos] == ch.CH_STAR or s.source[s.pos] == ch.CH_EQUAL)) {
            const exp_start = s.pos;
            s.skipToStatementEndInBlock();
            var exp_text = s.sliceTrimmed(exp_start, s.pos);
            if (exp_text.len > 0 and exp_text[exp_text.len - 1] == ';') exp_text = exp_text[0 .. exp_text.len - 1];
            if (exp_text.len > 0) {
                const line = std.fmt.allocPrint(s.allocator, "{s}export {s};", .{ indent, exp_text }) catch continue;
                lines.append(line) catch {};
            }
        } else {
            s.skipToStatementEndInBlock();
        }
    }

    if (lines.items.len == 0) return "{}";
    // Direct alloc — pre-compute total and emit in one pass.
    var total_len: usize = 4; // "{\n" + "\n}"
    for (lines.items) |line| total_len += line.len;
    total_len += lines.items.len - 1; // newlines between
    const buf = s.allocator.alloc(u8, total_len) catch return "{}";
    buf[0] = '{';
    buf[1] = '\n';
    var rp: usize = 2;
    @memcpy(buf[rp..][0..lines.items[0].len], lines.items[0]);
    rp += lines.items[0].len;
    for (lines.items[1..]) |line| {
        buf[rp] = '\n';
        rp += 1;
        @memcpy(buf[rp..][0..line.len], line);
        rp += line.len;
    }
    buf[rp] = '\n';
    rp += 1;
    buf[rp] = '}';
    rp += 1;
    return buf[0..rp];
}

// ========================================================================
// Clean brace block helper
// ========================================================================

/// Strip trailing inline comments from a line (respecting strings)
fn stripTrailingInlineComment(line: []const u8) []const u8 {
    // Fast path: most lines have no `/` at all — `indexOfChar` SIMD-scans for it
    // in a single pass. If absent, we know there's no inline comment and can
    // skip the string-state walking entirely.
    const slash_idx = ch.indexOfChar(line, '/', 0);
    if (slash_idx == null) {
        // Trim trailing whitespace.
        var end = line.len;
        while (end > 0 and (line[end - 1] == ' ' or line[end - 1] == '\t' or line[end - 1] == '\r')) end -= 1;
        return line[0..end];
    }

    var in_string: u8 = 0;
    var i: usize = 0;
    while (i < line.len) {
        const c = line[i];
        if (in_string != 0) {
            if (c == '\\') {
                i += 2;
                continue;
            }
            if (c == in_string) in_string = 0;
            i += 1;
            continue;
        }
        if (c == '\'' or c == '"' or c == '`') {
            in_string = c;
            i += 1;
            continue;
        }
        if (c == '/' and i + 1 < line.len and line[i + 1] == '/') {
            // Trim trailing whitespace before //
            var end = i;
            while (end > 0 and (line[end - 1] == ' ' or line[end - 1] == '\t')) end -= 1;
            return line[0..end];
        }
        i += 1;
    }
    // Trim trailing whitespace
    var end = line.len;
    while (end > 0 and (line[end - 1] == ' ' or line[end - 1] == '\t' or line[end - 1] == '\r')) end -= 1;
    return line[0..end];
}

/// Strip inline comments from a brace block and normalize indentation
pub fn cleanBraceBlock(s: *Scanner, raw: []const u8) []const u8 {
    if (raw.len < 2) return raw;

    // Fast path: no comment markers, no semicolons, and ≤2-space indent → body is already clean.
    // This avoids line-by-line processing for simple interface/namespace bodies.
    if (ch.indexOfChar(raw, '/', 0) == null and ch.indexOfChar(raw, ';', 0) == null) {
        // Verify first member line has ≤ 2-space indentation (else re-indent is needed)
        var needs_reindent = false;
        if (ch.indexOfChar(raw, '\n', 0)) |nl| {
            var after = nl + 1;
            var indent: usize = 0;
            while (after < raw.len and (raw[after] == ' ' or raw[after] == '\t')) {
                indent += 1;
                after += 1;
            }
            if (after < raw.len and raw[after] != '\n' and raw[after] != '\r' and
                raw[after] != '}' and raw[after] != ']' and indent > 2)
            {
                needs_reindent = true;
            }
        }
        if (!needs_reindent) return raw;
    }

    // Check if there are any comment markers — single scan for '/' and only do
    // the multi-byte verification if found.
    const has_comments = blk: {
        var i: usize = 0;
        while (ch.indexOfChar(raw, '/', i)) |slash_idx| {
            if (slash_idx + 1 < raw.len and (raw[slash_idx + 1] == '/' or raw[slash_idx + 1] == '*')) {
                break :blk true;
            }
            i = slash_idx + 1;
        }
        break :blk false;
    };

    // Split raw text by newlines with SIMD indexOfChar and stack-buffer <=32 lines.
    var stack_lines: [32][]const u8 = undefined;
    var stack_indents: [32]usize = undefined;
    var stack_len: usize = 0;
    var heap_lines: ?std.array_list.Managed([]const u8) = null;
    var heap_indents: ?std.array_list.Managed(usize) = null;
    defer if (heap_lines) |*hl| hl.deinit();
    defer if (heap_indents) |*hi| hi.deinit();
    var in_block_comment = false;
    var block_comment_indent: usize = 0;
    var min_indent: usize = std.math.maxInt(usize);

    var line_start: usize = 0;
    while (line_start <= raw.len) {
        const nl = ch.indexOfChar(raw, '\n', line_start);
        const line_end = nl orelse raw.len;
        const line = raw[line_start..line_end];
        line_start = if (nl) |n| n + 1 else raw.len + 1;

        var cleaned_line: []const u8 = undefined;
        var iw: usize = 0;
        var ct: []const u8 = undefined;

        if (has_comments) {
            var work = line;
            var stripped_leading_comment = false;
            var orig_indent: usize = 0;
            while (orig_indent < line.len and (line[orig_indent] == ' ' or line[orig_indent] == '\t')) orig_indent += 1;

            if (in_block_comment) {
                if (ch.indexOf(work, "*/", 0)) |close_idx| {
                    in_block_comment = false;
                    work = work[close_idx + 2 ..];
                    stripped_leading_comment = true;
                    orig_indent = block_comment_indent;
                } else {
                    continue;
                }
            }

            // Strip any leading inline block comments on the line (e.g. `/* note */ bar: string;`).
            while (true) {
                const wt = ch.sliceTrimmed(work, 0, work.len);
                if (wt.len >= 2 and wt[0] == '/' and wt[1] == '*') {
                    if (ch.indexOf(wt, "*/", 2)) |close_idx| {
                        work = wt[close_idx + 2 ..];
                        stripped_leading_comment = true;
                        continue;
                    } else {
                        in_block_comment = true;
                        block_comment_indent = orig_indent;
                        work = "";
                        break;
                    }
                }
                break;
            }

            const trimmed = ch.sliceTrimmed(work, 0, work.len);
            if (trimmed.len == 0) continue;

            // Skip standalone comment lines
            if (trimmed[0] == '/' and trimmed.len > 1 and trimmed[1] == '/') continue;
            if (!stripped_leading_comment and trimmed[0] == '*') continue;

            // Strip trailing inline comments and whitespace
            cleaned_line = stripTrailingInlineComment(work);
            if (cleaned_line.len > 0 and cleaned_line[cleaned_line.len - 1] == ';')
                cleaned_line = cleaned_line[0 .. cleaned_line.len - 1];
            while (iw < cleaned_line.len and (cleaned_line[iw] == ' ' or cleaned_line[iw] == '\t')) iw += 1;
            var ct_end = cleaned_line.len;
            while (ct_end > iw and ch.isWhitespace(cleaned_line[ct_end - 1])) ct_end -= 1;
            ct = cleaned_line[iw..ct_end];
            if (ct.len == 0) continue;
            if (stripped_leading_comment) {
                iw = orig_indent;
                if (orig_indent > 0) {
                    const indented = s.allocator.alloc(u8, orig_indent + ct.len) catch return raw;
                    @memset(indented[0..orig_indent], ' ');
                    @memcpy(indented[orig_indent..], ct);
                    cleaned_line = indented;
                } else {
                    cleaned_line = ct;
                }
            }
        } else {
            // No comments — trim trailing whitespace and leading indent in one pass
            var end = line.len;
            while (end > 0 and (line[end - 1] == ' ' or line[end - 1] == '\t' or line[end - 1] == '\r')) end -= 1;
            if (end == 0) continue;
            cleaned_line = line[0..end];
            if (cleaned_line[cleaned_line.len - 1] == ';')
                cleaned_line = cleaned_line[0 .. cleaned_line.len - 1];
            while (iw < cleaned_line.len and (cleaned_line[iw] == ' ' or cleaned_line[iw] == '\t')) iw += 1;
            var ct_end = cleaned_line.len;
            while (ct_end > iw and ch.isWhitespace(cleaned_line[ct_end - 1])) ct_end -= 1;
            ct = cleaned_line[iw..ct_end];
            if (ct.len == 0) continue;
        }

        if (!(ct.len == 1 and (ct[0] == '{' or ct[0] == '}'))) {
            if (iw < min_indent) min_indent = iw;
        }

        if (heap_lines) |*hl| {
            hl.append(cleaned_line) catch {};
            heap_indents.?.append(iw) catch {};
        } else if (stack_len < stack_lines.len) {
            stack_lines[stack_len] = cleaned_line;
            stack_indents[stack_len] = iw;
            stack_len += 1;
        } else {
            const est_lines = @max(raw.len / 24, 64);
            var hl = std.array_list.Managed([]const u8).init(s.allocator);
            hl.ensureTotalCapacity(est_lines) catch {};
            hl.appendSlice(&stack_lines) catch {};
            hl.append(cleaned_line) catch {};
            var hi = std.array_list.Managed(usize).init(s.allocator);
            hi.ensureTotalCapacity(est_lines) catch {};
            hi.appendSlice(&stack_indents) catch {};
            hi.append(iw) catch {};
            heap_lines = hl;
            heap_indents = hi;
        }
    }

    const filtered_items: []const []const u8 = if (heap_lines) |*hl| hl.items else stack_lines[0..stack_len];
    const indent_items: []const usize = if (heap_indents) |*hi| hi.items else stack_indents[0..stack_len];

    if (filtered_items.len == 0) return "{}";

    // Direct alloc: output ≤ raw.len (we're only removing/shifting content)
    const buf = s.allocator.alloc(u8, raw.len) catch return raw;
    var pos: usize = 0;

    // If minIndent <= 2, return filtered lines as-is
    if (min_indent == std.math.maxInt(usize) or min_indent <= 2) {
        for (filtered_items, 0..) |line, i| {
            if (i > 0) {
                buf[pos] = '\n';
                pos += 1;
            }
            @memcpy(buf[pos..][0..line.len], line);
            pos += line.len;
        }
        return buf[0..pos];
    }

    // Re-indent: offset = minIndent - 2
    const offs = min_indent - 2;
    for (filtered_items, 0..) |line, i| {
        if (i > 0) {
            buf[pos] = '\n';
            pos += 1;
        }

        const ct = ch.sliceTrimmed(line, 0, line.len);
        if (ct.len == 1 and ct[0] == '{') {
            buf[pos] = '{';
            pos += 1;
            continue;
        }

        const current_indent = indent_items[i];
        if (current_indent > min_indent) {
            @memcpy(buf[pos..][0..line.len], line);
            pos += line.len;
        } else if (current_indent == min_indent and ct.len > 0 and (ct[0] == '}' or ct[0] == ']' or ct[0] == ')')) {
            @memcpy(buf[pos..][0..line.len], line);
            pos += line.len;
        } else {
            const new_indent = if (current_indent >= offs) current_indent - offs else 0;
            @memset(buf[pos..][0..new_indent], ' ');
            pos += new_indent;
            @memcpy(buf[pos..][0..ct.len], ct);
            pos += ct.len;
        }
    }

    return buf[0..pos];
}

// ========================================================================
// Declare handler
// ========================================================================

/// Handle `declare ...` after `declare` keyword
pub fn handleDeclare(s: *Scanner, stmt_start: usize, is_exported: bool) void {
    // First-byte dispatch — most declare keywords are uniquely identified by
    // their first byte, so we avoid running the full matchWord scan against
    // unrelated keywords (each matchWord costs a length+boundary check).
    if (s.pos >= s.len) return;
    const c0 = s.source[s.pos];
    if (c0 == 'f' and s.matchWord("function")) {
        const decl = extractFunction(s, stmt_start, is_exported, false, false);
        if (decl) |d| s.declarations.append(d) catch {};
    } else if (c0 == 'a') {
        if (s.matchWord("async")) {
            s.pos += 5;
            s.skipWhitespaceAndComments();
            if (s.matchWord("function")) {
                const decl = extractFunction(s, stmt_start, is_exported, true, false);
                if (decl) |d| s.declarations.append(d) catch {};
            }
        } else if (s.matchWord("abstract")) {
            s.pos += 8;
            s.skipWhitespaceAndComments();
            if (s.matchWord("class")) {
                const decl = extractClass(s, stmt_start, is_exported, true, false);
                s.declarations.append(decl) catch {};
            }
        }
    } else if (c0 == 'c') {
        if (s.matchWord("class")) {
            const decl = extractClass(s, stmt_start, is_exported, false, false);
            s.declarations.append(decl) catch {};
        } else if (s.matchWord("const")) {
            const saved_pos = s.pos;
            s.pos += 5;
            s.skipWhitespaceAndComments();
            if (s.matchWord("enum")) {
                s.pos = saved_pos + 5;
                s.skipWhitespaceAndComments();
                const decl = extractEnum(s, stmt_start, is_exported, true);
                s.declarations.append(decl) catch {};
            } else {
                s.pos = saved_pos;
                const decls = extractVariable(s, stmt_start, "const", is_exported);
                for (decls) |d| {
                    if (is_exported or !s.external_module) {
                        if (!is_exported) s.has_non_exported_ambient_var = true;
                        s.declarations.append(d) catch {};
                    } else s.putNonExportedType(d.name, d);
                }
            }
        }
    } else if (c0 == 'i' and s.matchWord("interface")) {
        const decl = extractInterface(s, stmt_start, is_exported);
        s.declarations.append(decl) catch {};
    } else if (c0 == 't' and s.matchWord("type")) {
        const decl = extractTypeAlias(s, stmt_start, is_exported);
        s.declarations.append(decl) catch {};
    } else if (c0 == 'e' and s.matchWord("enum")) {
        const decl = extractEnum(s, stmt_start, is_exported, false);
        s.declarations.append(decl) catch {};
    } else if ((c0 == 'l' and s.matchWord("let")) or (c0 == 'v' and s.matchWord("var"))) {
        // First-char dispatch saves a redundant matchWord call.
        const kind: []const u8 = if (c0 == 'l') "let" else "var";
        const decls = extractVariable(s, stmt_start, kind, is_exported);
        for (decls) |d| {
            if (is_exported or !s.external_module) {
                if (!is_exported) s.has_non_exported_ambient_var = true;
                s.declarations.append(d) catch {};
            } else s.putNonExportedType(d.name, d);
        }
    } else if (c0 == 'm' and s.matchWord("module")) {
        const decl = extractModule(s, stmt_start, is_exported, "module");
        s.declarations.append(decl) catch {};
    } else if (c0 == 'n' and s.matchWord("namespace")) {
        const decl = extractModule(s, stmt_start, is_exported, "namespace");
        s.declarations.append(decl) catch {};
    } else if (c0 == 'g' and s.matchWord("global")) {
        s.pos += 6;
        s.skipWhitespaceAndComments();
        const body = if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) buildNamespaceBodyDts(s, "  ", "", true) else "{}";
        // Direct alloc — fixed prefix + body slice.
        const prefix = "declare global ";
        const text_buf = blk: {
            const buf = s.allocator.alloc(u8, prefix.len + body.len) catch break :blk @as([]const u8, "");
            @memcpy(buf[0..prefix.len], prefix);
            @memcpy(buf[prefix.len..][0..body.len], body);
            break :blk @as([]const u8, buf);
        };
        const comments = extractLeadingComments(s, stmt_start);
        s.declarations.append(.{
            .kind = .module_decl,
            .name = "global",
            .text = text_buf,
            .is_exported = false,
            .module_form = .global,
            .leading_comments = comments,
            .start = stmt_start,
            .end = s.pos,
        }) catch {};
    } else {
        s.skipToStatementEnd();
    }
}

fn checkPrivateClassBodyAllocations(allocator: Allocator) !void {
    var arena = std.heap.ArenaAllocator.init(allocator);
    defer arena.deinit();
    const body = "{ static #static_value: number = 7; private brand: undefined; private hidden(value: number): number { return value } get #value(): number { return 7 } set #value(value: number) { void value } protected constructor(/** secret */ private readonly token: number = 7, public value: string = 'ready', public total = Math.abs(-1)) {} computed = Math.abs(-1); static readonly computed = Math.abs(-1); publicMethod(): string { return this.value } }";
    var s = Scanner.init(std.testing.allocator, body, true, false);
    defer s.deinit();
    s.allocator = arena.allocator();
    const output = try buildClassBodyDtsChecked(&s);
    if (s.pending_error) |err| return err;
    try std.testing.expect(std.mem.indexOf(u8, output, "private brand;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "private hidden;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "#private;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "static #private_static;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "private token;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "protected constructor(") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "publicMethod(): string;") != null);
    try std.testing.expect(std.mem.indexOf(u8, output, "ReturnType<typeof Math.abs>") != null);
}

test "private class projection propagates backing allocation failures" {
    try std.testing.checkAllAllocationFailures(std.testing.allocator, checkPrivateClassBodyAllocations, .{});
}

fn checkExpandedDefaultParameter(backing: Allocator) !void {
    var arena = std.heap.ArenaAllocator.init(backing);
    defer arena.deinit();
    var state = Scanner.init(arena.allocator(), "function record() { return { first: 'one', second: 2, third: true, fourth: ['four'], fifth: 'five' } } export function consume(item = record()) { return item }", false, false);
    defer state.deinit();
    _ = try state.scan();
    var found = false;
    for (state.declarations.items) |declaration| {
        if (std.mem.eql(u8, declaration.name, "consume")) {
            found = true;
            try std.testing.expect(std.mem.indexOf(u8, declaration.text, "consume(item?: {") != null);
            try std.testing.expect(std.mem.indexOf(u8, declaration.text, "fourth: string[]") != null);
            try std.testing.expect(declaration.text.len > 100);
        }
    }
    try std.testing.expect(found);
}

test "inferred call defaults can expand beyond source parameter length without overrunning allocation" {
    try checkExpandedDefaultParameter(std.testing.allocator);
    try std.testing.checkAllAllocationFailures(std.testing.allocator, checkExpandedDefaultParameter, .{});
}

test "type alias ASI preserves multiline operands and stops before runtime statements" {
    const bodies = [_][]const u8{
        "T | undefined",
        "T\n | undefined",
        "T |\n undefined",
        "T\n extends object\n ? T\n : never",
        "keyof\n T",
        "typeof\n value",
        "readonly\n T[]",
        "import\n ('module').Value",
        "()\n => T",
        "T\n ['key']",
        "Record\n <string, T>",
        "'literal' // comment",
        "T /* comment\n */",
        "T /* comment\n */ | undefined",
    };
    for (bodies) |body| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const source = try std.fmt.allocPrint(arena.allocator(), "type Maybe = {s}\nreturn value", .{body});
        var state = Scanner.init(arena.allocator(), source, false, false);
        defer state.deinit();
        const declaration = extractTypeAlias(&state, 0, false);
        const expected = try std.fmt.allocPrint(arena.allocator(), "type Maybe = {s}", .{body});
        try std.testing.expectEqualStrings(expected, declaration.text);
        state.skipWhitespaceAndComments();
        try std.testing.expect(state.matchWord("return"));
    }
}
