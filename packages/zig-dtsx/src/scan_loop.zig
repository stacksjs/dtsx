/// Main scan loop - first-character dispatch for keyword detection.
/// Port of scanner.ts lines 2600-2994.
const std = @import("std");
const ch = @import("char_utils.zig");
const types = @import("types.zig");
const Scanner = @import("scanner.zig").Scanner;
const ext = @import("extractors.zig");
const type_inf = @import("type_inference.zig");
const Declaration = types.Declaration;

/// Main scan loop: iterate through source and extract declarations
pub fn scanMainLoop(s: *Scanner) !void {
    while (s.pos < s.len and s.pending_error == null) {
        s.skipWhitespaceAndComments();
        if (s.pos >= s.len) break;
        if (s.skipRuntimeStatement()) {
            s.has_unknown_top_level_stmt = true;
            continue;
        }

        const stmt_start = s.pos;
        const ch0 = s.source[s.pos];

        if (ch0 == 'i') {
            // Combined dispatch for both 'i'-keywords ("import" / "interface") —
            // saves an extra first-char check vs the previous separate branches.
            if (s.matchWord("import")) {
                const after_import = s.peekAfterWord("import");
                if (after_import == '(' or after_import == '.') {
                    s.has_unknown_top_level_stmt = true;
                    s.pos += 6;
                    s.skipToStatementEnd();
                } else if (try tryExtractImportAlias(s, stmt_start)) |alias_decl| {
                    s.putNonExportedType(alias_decl.name, alias_decl);
                } else {
                    s.external_module = true;
                    const decl = ext.extractImport(s, stmt_start);
                    try s.declarations.append(decl);
                }
            } else if (s.matchWord("interface")) {
                const decl = ext.extractInterface(s, stmt_start, false);
                s.putNonExportedType(decl.name, decl);
            } else {
                s.has_unknown_top_level_stmt = true;
                s.pos += 1;
                s.skipToStatementEnd();
            }
        } else if (ch0 == 'e') {
            // Combined dispatch for "export" / "enum".
            if (s.matchWord("export")) {
                s.external_module = true;
                try handleExport(s, stmt_start);
            } else if (s.matchWord("enum")) {
                const decl = ext.extractEnum(s, stmt_start, false, false);
                s.putNonExportedType(decl.name, decl);
                try s.declarations.append(decl);
            } else {
                s.has_unknown_top_level_stmt = true;
                s.pos += 1;
                s.skipToStatementEnd();
            }
        } else if (ch0 == 'd' and s.matchWord("declare")) {
            s.pos += 7;
            s.skipWhitespaceAndComments();
            ext.handleDeclare(s, stmt_start, false);
        } else if (ch0 == 't' and s.matchWord("type")) {
            const decl = ext.extractTypeAlias(s, stmt_start, false);
            s.putNonExportedType(decl.name, decl);
            try s.declarations.append(decl);
        } else if (ch0 == 'f' and s.matchWord("function")) {
            const decl = ext.extractFunction(s, stmt_start, false, false, false);
            if (decl) |d| try s.putNonExportedFunction(d);
        } else if (ch0 == 'a') {
            if (s.matchWord("async")) {
                s.pos += 5;
                s.skipWhitespaceAndComments();
                if (s.matchWord("function")) {
                    const decl = ext.extractFunction(s, stmt_start, false, true, false);
                    if (decl) |d| try s.putNonExportedFunction(d);
                } else {
                    s.has_unknown_top_level_stmt = true;
                    s.skipToStatementEnd();
                }
            } else if (s.matchWord("abstract")) {
                s.pos += 8;
                s.skipWhitespaceAndComments();
                if (s.matchWord("class")) {
                    const decl = ext.extractClass(s, stmt_start, false, true, false);
                    s.putNonExportedType(decl.name, decl);
                    try s.declarations.append(decl);
                } else {
                    s.has_unknown_top_level_stmt = true;
                    s.skipToStatementEnd();
                }
            } else if (s.matchWord("await") and s.isAwaitUsingBinding()) {
                s.pos += 5;
                s.skipWhitespaceAndComments();
                const decls = ext.extractVariable(s, stmt_start, "const", false);
                for (decls) |decl| s.putNonExportedType(decl.name, decl);
            } else {
                s.has_unknown_top_level_stmt = true;
                s.pos += 1;
                s.skipToStatementEnd();
            }
        } else if (ch0 == 'c') {
            if (s.matchWord("class")) {
                const decl = ext.extractClass(s, stmt_start, false, false, false);
                s.putNonExportedType(decl.name, decl);
                try s.declarations.append(decl);
            } else if (s.matchWord("const")) {
                const saved_pos = s.pos;
                s.pos += 5;
                s.skipWhitespaceAndComments();
                if (s.matchWord("enum")) {
                    s.pos = saved_pos + 5;
                    s.skipWhitespaceAndComments();
                    const decl = ext.extractEnum(s, stmt_start, false, true);
                    s.putNonExportedType(decl.name, decl);
                    try s.declarations.append(decl);
                } else {
                    s.pos = saved_pos;
                    const decls = ext.extractVariable(s, stmt_start, "const", false);
                    for (decls) |decl| s.putNonExportedType(decl.name, decl);
                }
            } else {
                s.has_unknown_top_level_stmt = true;
                s.pos += 1;
                s.skipToStatementEnd();
            }
        } else if ((ch0 == 'l' and s.matchWord("let")) or (ch0 == 'v' and s.matchWord("var"))) {
            // Retain source metadata for value-site inference and private
            // closure; this does not make a private variable an emission root.
            const kind: []const u8 = if (ch0 == 'l') "let" else "var";
            const decls = ext.extractVariable(s, stmt_start, kind, false);
            for (decls) |decl| s.putNonExportedType(decl.name, decl);
        } else if (ch0 == 'u' and s.matchWord("using") and s.isUsingBinding()) {
            const decls = ext.extractVariable(s, stmt_start, "const", false);
            for (decls) |decl| s.putNonExportedType(decl.name, decl);
        } else if ((ch0 == 'm' and s.matchWord("module") and s.isModuleLikeDeclaration(6)) or (ch0 == 'n' and s.matchWord("namespace"))) {
            // Both module/namespace dispatch to the same extractor; share the
            // append step and pick the keyword from the first byte.
            const kw: []const u8 = if (ch0 == 'm') "module" else "namespace";
            const decl = ext.extractModule(s, stmt_start, false, kw);
            try s.declarations.append(decl);
        } else {
            // Skip unknown top-level content
            if (ch0 == ch.CH_SEMI) {
                s.pos += 1;
            } else if (ch0 == ch.CH_SQUOTE or ch0 == ch.CH_DQUOTE) {
                s.skipString(ch0);
                if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
            } else if (ch0 == ch.CH_BACKTICK) {
                s.skipTemplateLiteral();
                if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
            } else if (ch0 == ch.CH_AT) {
                skipLeadingDecorators(s);
            } else {
                s.has_unknown_top_level_stmt = true;
                s.pos += 1;
                s.skipToStatementEnd();
            }
        }
    }
}

pub fn skipLeadingDecorators(s: *Scanner) void {
    while (s.pos < s.len and s.source[s.pos] == ch.CH_AT) {
        s.pos += 1;
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_LPAREN) {
            _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
        } else {
            _ = s.readIdent();
        }
        while (s.pos < s.len) {
            const before_ws = s.pos;
            s.skipWhitespaceAndComments();
            if (s.pos >= s.len) break;
            const dc = s.source[s.pos];
            if (dc == ch.CH_DOT) {
                s.pos += 1;
                s.skipWhitespaceAndComments();
                _ = s.readIdent();
            } else if (dc == ch.CH_LBRACKET and ch.indexOfChar(s.source[before_ws..s.pos], '\n', 0) == null) {
                _ = s.findMatchingClose(ch.CH_LBRACKET, ch.CH_RBRACKET);
            } else if (dc == ch.CH_LANGLE) {
                _ = s.findMatchingClose(ch.CH_LANGLE, ch.CH_RANGLE);
            } else if (dc == ch.CH_LPAREN) {
                _ = s.findMatchingClose(ch.CH_LPAREN, ch.CH_RPAREN);
            } else {
                s.pos = before_ws;
                break;
            }
        }
        s.skipWhitespaceAndComments();
    }
}

/// Handle `export ...` after `export` keyword
fn handleExport(s: *Scanner, stmt_start: usize) !void {
    s.pos += 6; // skip 'export'
    s.skipWhitespaceAndComments();
    skipLeadingDecorators(s);
    if (s.pos >= s.len) return;
    const ech = s.source[s.pos];

    if (ech == 'd' and s.matchWord("default")) {
        s.pos += 7;
        s.skipWhitespaceAndComments();
        skipLeadingDecorators(s);
        if (s.pos >= s.len) return;
        const expression_start = s.pos;
        const dch = s.source[s.pos];

        if (dch == 'f' and s.matchWord("function")) {
            const decl = ext.extractFunction(s, stmt_start, true, false, true);
            if (decl) |d| try s.declarations.append(d);
        } else if (dch == 'c' and s.matchWord("class")) {
            const decl = ext.extractClass(s, stmt_start, true, false, true);
            try s.declarations.append(decl);
        } else if (dch == 'i' and s.matchWord("interface")) {
            const decl = ext.extractInterfaceDefault(s, stmt_start, true, true);
            try s.declarations.append(decl);
        } else if (dch == 'a') {
            // Combined dispatch — both async and abstract start with 'a',
            // and only one matchWord runs per code path.
            if (s.matchWord("async")) {
                s.pos += 5;
                const after_async = s.pos;
                s.skipWhitespaceAndComments();
                const has_line_break = std.mem.indexOfAny(u8, s.source[after_async..s.pos], "\r\n") != null;
                if (!has_line_break and s.matchWord("function")) {
                    const decl = ext.extractFunction(s, stmt_start, true, true, true);
                    if (decl) |d| try s.declarations.append(d);
                } else {
                    s.pos = expression_start;
                    try extractDefaultExpression(s, stmt_start, expression_start);
                }
            } else if (s.matchWord("abstract")) {
                s.pos += 8;
                const after_abstract = s.pos;
                s.skipWhitespaceAndComments();
                const has_line_break = std.mem.indexOfAny(u8, s.source[after_abstract..s.pos], "\r\n") != null;
                if (!has_line_break and s.matchWord("class")) {
                    const decl = ext.extractClass(s, stmt_start, true, true, true);
                    try s.declarations.append(decl);
                } else {
                    s.pos = expression_start;
                    try extractDefaultExpression(s, stmt_start, expression_start);
                }
            } else {
                try extractDefaultExpression(s, stmt_start, expression_start);
            }
        } else {
            try extractDefaultExpression(s, stmt_start, expression_start);
        }
    } else if (ech == 't' and s.matchWord("type")) {
        const saved_pos = s.pos;
        s.pos += 4;
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_LBRACE) {
            s.skipExportBraces();
            const text = s.sliceTrimmed(stmt_start, s.pos);
            const comments = ext.extractLeadingComments(s, stmt_start);
            try s.declarations.append(.{
                .kind = .export_decl,
                .name = "",
                .text = text,
                .is_exported = true,
                .is_type_only = true,
                .leading_comments = comments,
                .start = stmt_start,
                .end = s.pos,
            });
        } else if (s.pos < s.len and s.source[s.pos] == ch.CH_STAR) {
            s.skipExportStar();
            const text = s.sliceTrimmed(stmt_start, s.pos);
            try s.declarations.append(.{
                .kind = .export_decl,
                .name = "",
                .text = text,
                .is_exported = true,
                .is_type_only = true,
                .start = stmt_start,
                .end = s.pos,
            });
        } else {
            s.pos = saved_pos;
            const decl = ext.extractTypeAlias(s, stmt_start, true);
            try s.declarations.append(decl);
        }
    } else if (ech == 'i' and s.matchWord("interface")) {
        const decl = ext.extractInterface(s, stmt_start, true);
        try s.declarations.append(decl);
    } else if (ech == 'f' and s.matchWord("function")) {
        const decl = ext.extractFunction(s, stmt_start, true, false, false);
        if (decl) |d| try s.declarations.append(d);
    } else if (ech == 'a') {
        // Combined dispatch — both async and abstract start with 'a',
        // and only one matchWord runs in any given path.
        if (s.matchWord("async")) {
            s.pos += 5;
            s.skipWhitespaceAndComments();
            if (s.matchWord("function")) {
                const decl = ext.extractFunction(s, stmt_start, true, true, false);
                if (decl) |d| try s.declarations.append(d);
            } else {
                s.skipToStatementEnd();
            }
        } else if (s.matchWord("abstract")) {
            s.pos += 8;
            s.skipWhitespaceAndComments();
            if (s.matchWord("class")) {
                const decl = ext.extractClass(s, stmt_start, true, true, false);
                try s.declarations.append(decl);
            }
        } else if (s.matchWord("as")) {
            s.skipToStatementEnd();
            const text = s.sliceTrimmed(stmt_start, s.pos);
            if (text.len > 0) {
                const comments = ext.extractLeadingComments(s, stmt_start);
                try s.declarations.append(.{
                    .kind = .export_decl,
                    .name = "",
                    .text = text,
                    .is_exported = true,
                    .leading_comments = comments,
                    .start = stmt_start,
                    .end = s.pos,
                });
            }
        } else {
            s.skipToStatementEnd();
        }
    } else if (ech == 'c') {
        if (s.matchWord("class")) {
            const decl = ext.extractClass(s, stmt_start, true, false, false);
            try s.declarations.append(decl);
        } else if (s.matchWord("const")) {
            const saved_pos = s.pos;
            s.pos += 5;
            s.skipWhitespaceAndComments();
            if (s.matchWord("enum")) {
                s.pos = saved_pos + 5;
                s.skipWhitespaceAndComments();
                const decl = ext.extractEnum(s, stmt_start, true, true);
                try s.declarations.append(decl);
            } else {
                s.pos = saved_pos;
                const decls = ext.extractVariable(s, stmt_start, "const", true);
                for (decls) |d| try s.declarations.append(d);
            }
        } else {
            s.skipToStatementEnd();
        }
    } else if (ech == 'l' and s.matchWord("let")) {
        const decls = ext.extractVariable(s, stmt_start, "let", true);
        for (decls) |d| try s.declarations.append(d);
    } else if (ech == 'v' and s.matchWord("var")) {
        const decls = ext.extractVariable(s, stmt_start, "var", true);
        for (decls) |d| try s.declarations.append(d);
    } else if (ech == 'e' and s.matchWord("enum")) {
        const decl = ext.extractEnum(s, stmt_start, true, false);
        try s.declarations.append(decl);
    } else if (ech == 'd' and s.matchWord("declare")) {
        s.pos += 7;
        s.skipWhitespaceAndComments();
        ext.handleDeclare(s, stmt_start, true);
    } else if ((ech == 'n' and s.matchWord("namespace")) or (ech == 'm' and s.matchWord("module") and s.isModuleLikeDeclaration(6))) {
        // Same extractor for both — pick the keyword from the first byte.
        const kw: []const u8 = if (ech == 'n') "namespace" else "module";
        const decl = ext.extractModule(s, stmt_start, true, kw);
        try s.declarations.append(decl);
    } else if (ech == ch.CH_LBRACE) {
        s.skipExportBraces();
        const text = s.sliceTrimmed(stmt_start, s.pos);
        // type-only exports start with "export type {…} " — use startsWith
        // instead of scanning the entire text with ch.contains.
        const is_type_only = ch.startsWith(text, "export type");
        const comments = ext.extractLeadingComments(s, stmt_start);
        try s.declarations.append(.{
            .kind = .export_decl,
            .name = "",
            .text = text,
            .is_exported = true,
            .is_type_only = is_type_only,
            .leading_comments = comments,
            .start = stmt_start,
            .end = s.pos,
        });
    } else if (ech == ch.CH_STAR) {
        s.skipExportStar();
        const text = s.sliceTrimmed(stmt_start, s.pos);
        const comments = ext.extractLeadingComments(s, stmt_start);
        // Extract source from 'from "..."'. indexOfChar is the single-byte
        // SIMD path; the previous indexOf with a 1-char needle was strictly slower.
        var export_source: []const u8 = "";
        const from_idx = ch.indexOf(text, "from ", 0);
        if (from_idx) |fi| {
            var qi = fi + 5;
            while (qi < text.len and (text[qi] == ' ' or text[qi] == '\t')) qi += 1;
            if (qi < text.len and (text[qi] == '\'' or text[qi] == '"')) {
                const quote = text[qi];
                if (ch.indexOfChar(text, quote, qi + 1)) |qe| export_source = text[qi + 1 .. qe];
            }
        }
        try s.declarations.append(.{
            .kind = .export_decl,
            .name = "",
            .text = text,
            .is_exported = true,
            .source_module = export_source,
            .leading_comments = comments,
            .start = stmt_start,
            .end = s.pos,
        });
    } else {
        s.skipToStatementEnd();
        const text = s.sliceTrimmed(stmt_start, s.pos);
        if (text.len > 0) {
            try s.declarations.append(.{
                .kind = .export_decl,
                .name = "",
                .text = text,
                .is_exported = true,
                .start = stmt_start,
                .end = s.pos,
            });
        }
    }
}

fn extractDefaultExpression(s: *Scanner, stmt_start: usize, expression_start: usize) !void {
    s.skipToExpressionEnd();
    var expression = s.sliceTrimmed(expression_start, s.pos);
    if (expression.len > 0 and expression[expression.len - 1] == ';') expression = std.mem.trim(u8, expression[0 .. expression.len - 1], " \t\r\n");
    if (expression.len == 0) return;

    const comments = ext.extractLeadingComments(s, stmt_start);
    if (isEntityName(expression) and std.mem.indexOfScalar(u8, expression, '.') == null) {
        try s.declarations.append(.{
            .kind = .export_decl,
            .name = "default",
            .text = try std.fmt.allocPrint(s.allocator, "export default {s};", .{expression}),
            .is_exported = true,
            .leading_comments = comments,
            .start = stmt_start,
            .end = s.pos,
        });
        return;
    }

    var helper_name: []const u8 = "__dtsx_default_export__";
    if (s.hasDtsxPrefix()) {
        var suffix: usize = 1;
        while (ch.indexOf(s.source, helper_name, 0) != null) : (suffix += 1) {
            helper_name = try std.fmt.allocPrint(s.allocator, "__dtsx_default_export_{d}__", .{suffix});
        }
    }
    // An asserted expression declares its contract: `hcl() as (t: number) => string`.
    // Consult local semantic context and class expressions before falling back to narrow inference.
    // A dotted name is queried as written: `typeof namespace.value`.
    const inferred = (if (ch.contains(expression, "satisfies")) type_inf.extractSatisfiesType(expression) else null) orelse ext.extractAssertion(expression) orelse (try @import("semantic_context.zig").expressionType(s, expression)) orelse (try @import("class_expressions.zig").resolve(s, expression)) orelse if (isEntityName(expression)) "unknown" else try type_inf.inferNarrowType(s.allocator, expression, false, false, 0);
    const inferred_type = if (std.mem.eql(u8, inferred, "unknown") and isEntityName(expression))
        try std.fmt.allocPrint(s.allocator, "typeof {s}", .{expression})
    else
        inferred;
    try s.declarations.append(.{
        .kind = .variable_decl,
        .name = helper_name,
        .text = try std.fmt.allocPrint(s.allocator, "declare const {s}: {s};", .{ helper_name, inferred_type }),
        .type_annotation = inferred_type,
        .preserve_type_annotation = true,
        .modifiers = &.{"const"},
        .start = stmt_start,
        .end = s.pos,
    });
    try s.declarations.append(.{
        .kind = .export_decl,
        .name = "default",
        .text = try std.fmt.allocPrint(s.allocator, "export default {s};", .{helper_name}),
        .is_exported = true,
        .leading_comments = comments,
        .start = stmt_start,
        .end = s.pos,
    });
}

fn tryExtractImportAlias(s: *Scanner, stmt_start: usize) !?types.Declaration {
    const saved = s.pos;
    s.pos += 6; // skip 'import'
    s.skipWhitespaceAndComments();
    if (s.pos >= s.len or !ch.isIdentStart(s.source[s.pos])) {
        s.pos = saved;
        return null;
    }
    const alias_name = s.readIdent();
    if (alias_name.len == 0) {
        s.pos = saved;
        return null;
    }
    s.skipWhitespaceAndComments();
    if (s.pos >= s.len or s.source[s.pos] != ch.CH_EQUAL) {
        s.pos = saved;
        return null;
    }
    s.pos += 1; // skip '='
    s.skipWhitespaceAndComments();
    // Distinguish `import x = require('...')` from `import x = Namespace.Target`.
    if (s.matchWord("require") and s.peekAfterWord("require") == ch.CH_LPAREN) {
        s.pos = saved;
        return null;
    }
    const target_start = s.pos;
    const first_part = s.readIdent();
    if (first_part.len == 0) {
        s.pos = saved;
        return null;
    }
    while (true) {
        const before_dot = s.pos;
        s.skipWhitespaceAndComments();
        if (s.pos < s.len and s.source[s.pos] == ch.CH_DOT) {
            s.pos += 1;
            s.skipWhitespaceAndComments();
            _ = s.readIdent();
        } else {
            s.pos = before_dot;
            break;
        }
    }
    const target = s.sliceTrimmed(target_start, s.pos);
    while (s.pos < s.len and (s.source[s.pos] == ch.CH_SPACE or s.source[s.pos] == ch.CH_TAB)) s.pos += 1;
    if (s.pos < s.len and s.source[s.pos] == ch.CH_SEMI) s.pos += 1;
    const comments = ext.extractLeadingComments(s, stmt_start);
    const text = try std.fmt.allocPrint(s.allocator, "import {s} = {s};", .{ alias_name, target });
    return .{
        .kind = .type_decl,
        .name = alias_name,
        .text = text,
        .is_exported = false,
        .leading_comments = comments,
        .start = stmt_start,
        .end = s.pos,
    };
}

fn isEntityName(value: []const u8) bool {
    var expects_start = true;
    for (value) |c| {
        if (c == '.') {
            if (expects_start) return false;
            expects_start = true;
        } else if (expects_start) {
            if (!ch.isIdentStart(c)) return false;
            expects_start = false;
        } else if (!ch.isIdentChar(c)) return false;
    }
    return value.len > 0 and !expects_start;
}
