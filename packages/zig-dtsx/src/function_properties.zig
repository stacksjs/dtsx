const std = @import("std");
const types = @import("types.zig");
const syntax = @import("module_specifiers.zig");
const inference = @import("type_inference.zig");
const Allocator = std.mem.Allocator;
const Declaration = types.Declaration;
const TypeList = std.array_list.Managed([]const u8);
const Members = struct {
    map: std.StringHashMap(TypeList),
    order: std.array_list.Managed([]const u8),

    fn init(allocator: Allocator) Members {
        return .{ .map = std.StringHashMap(TypeList).init(allocator), .order = std.array_list.Managed([]const u8).init(allocator) };
    }

    fn getOrPut(self: *Members, key: []const u8) !std.StringHashMap(TypeList).GetOrPutResult {
        const gop = try self.map.getOrPut(key);
        if (!gop.found_existing) try self.order.append(key);
        return gop;
    }
};

fn text(source: []const u8, tokens: []const syntax.SyntaxToken, index: usize) []const u8 {
    return if (index < tokens.len) source[tokens[index].start..tokens[index].end] else "";
}
fn is(value: []const u8, expected: []const u8) bool {
    return std.mem.eql(u8, value, expected);
}
fn opens(value: []const u8) bool {
    return is(value, "(") or is(value, "[") or is(value, "{");
}
fn closes(value: []const u8) bool {
    return is(value, ")") or is(value, "]") or is(value, "}");
}
fn isReservedVarName(name: []const u8) bool {
    const reserved = [_][]const u8{
        "break",      "case",      "catch",     "class",     "const",     "continue",  "debugger",  "default",
        "delete",     "do",        "else",      "enum",      "export",    "extends",   "false",     "finally",
        "for",        "function",  "if",        "import",    "in",        "instanceof","new",       "null",
        "return",     "super",     "switch",    "this",      "throw",     "true",      "try",       "typeof",
        "var",        "void",      "while",     "with",      "yield",     "let",       "static",    "implements",
        "interface",  "package",   "private",   "protected", "public",    "await",     "eval",      "arguments",
    };
    for (reserved) |kw| if (is(name, kw)) return true;
    return false;
}
fn isAsiStopKeyword(token: []const u8) bool {
    return is(token, "export") or is(token, "const") or is(token, "let") or is(token, "var") or
        is(token, "function") or is(token, "class") or is(token, "interface") or is(token, "type") or
        is(token, "enum") or is(token, "namespace") or is(token, "declare") or is(token, "import") or
        is(token, "abstract") or is(token, "async");
}
fn isEntityNameTokens(value: []const u8, tokens: []const syntax.SyntaxToken) bool {
    if (tokens.len == 0 or tokens.len % 2 == 0) return false;
    for (tokens, 0..) |tok, i| {
        if (i % 2 == 0) {
            if (tok.kind != .word) return false;
        } else {
            if (!is(value[tok.start..tok.end], ".")) return false;
        }
    }
    return true;
}

/// Preserve source expando assignments by merging a namespace into its function.
/// Temporary maps and emitted text are owned by the source's arena.
pub fn attach(allocator: Allocator, source: []const u8, tokens: []const syntax.SyntaxToken, declarations: []Declaration, candidates: *std.StringHashMap(Declaration), groups: *const std.StringHashMapUnmanaged(std.array_list.Managed(Declaration))) !void {
    var overloaded = std.StringHashMap(void).init(allocator);
    defer overloaded.deinit();
    var counts = std.StringHashMap(usize).init(allocator);
    defer counts.deinit();
    for (declarations) |declaration| if (declaration.kind == .function_decl) {
        const count = (counts.get(declaration.name) orelse 0) + 1;
        try counts.put(declaration.name, count);
        if (count > 1) try overloaded.put(declaration.name, {});
    };
    var group_counts = groups.iterator();
    while (group_counts.next()) |group| if (group.value_ptr.items.len > 1) {
        try overloaded.put(group.key_ptr.*, {});
    };
    var bindings = std.StringHashMap(*Declaration).init(allocator);
    defer bindings.deinit();
    for (declarations) |*declaration| try bindings.put(declaration.name, declaration);
    var values = candidates.valueIterator();
    while (values.next()) |declaration| try bindings.put(declaration.name, declaration);
    var functions = std.StringHashMap(*Declaration).init(allocator);
    defer functions.deinit();
    for (declarations) |*declaration| if (declaration.kind == .function_decl) {
        try functions.put(declaration.name, declaration);
    };
    var private = candidates.valueIterator();
    while (private.next()) |declaration| if (declaration.kind == .function_decl and !functions.contains(declaration.name)) {
        try functions.put(declaration.name, declaration);
    };
    var overloads = groups.iterator();
    while (overloads.next()) |group| if (group.value_ptr.items.len > 0) {
        try functions.put(group.key_ptr.*, &group.value_ptr.items[group.value_ptr.items.len - 1]);
    };
    if (functions.count() == 0) return;
    var properties = std.StringHashMap(Members).init(allocator);
    var depth: i32 = 0;
    var index: usize = 0;
    while (index < tokens.len) : (index += 1) {
        const current = tokens[index];
        if (current.kind == .punctuation) {
            // Punctuation tokens are one byte; compare that byte directly.
            switch (source[current.start]) {
                '(', '[', '{' => depth += 1,
                ')', ']', '}' => depth -= 1,
                else => {},
            }
            continue;
        }
        const word = source[current.start..current.end];
        // Cheap structural checks first; hash the word only for `name.prop =`.
        if (depth != 0 or (index > 0 and is(text(source, tokens, index - 1), ".")) or index + 3 >= tokens.len or !is(text(source, tokens, index + 1), ".") or tokens[index + 2].kind != .word or !is(text(source, tokens, index + 3), "=") or is(text(source, tokens, index + 4), "=") or !functions.contains(word)) continue;
        const property = text(source, tokens, index + 2);
        const start = index + 4;
        var end = start;
        var nesting: i32 = 0;
        while (end < tokens.len) : (end += 1) {
            const token = text(source, tokens, end);
            if (nesting == 0 and is(token, ";")) break;
            if (nesting == 0 and end > start and std.mem.indexOfAny(u8, source[tokens[end - 1].end..tokens[end].start], "\r\n") != null and
                (isAsiStopKeyword(token) or (functions.contains(token) and is(text(source, tokens, end + 1), ".")))) break;
            if (opens(token)) nesting += 1 else if (closes(token)) nesting -= 1;
        }
        if (end == start) continue;
        const inferred = try assignedType(allocator, source[tokens[start].start..tokens[end - 1].end], &bindings, &overloaded, 0);
        const function = try properties.getOrPut(word);
        if (!function.found_existing) function.value_ptr.* = Members.init(allocator);
        const member = try function.value_ptr.getOrPut(property);
        if (!member.found_existing) member.value_ptr.* = TypeList.init(allocator);
        var duplicate = false;
        for (member.value_ptr.items) |previous| if (is(previous, inferred)) {
            duplicate = true;
            break;
        };
        if (!duplicate) try member.value_ptr.append(inferred);
        index = end - 1;
    }
    var entries = properties.iterator();
    while (entries.next()) |entry| {
        const declaration = functions.get(entry.key_ptr.*).?;
        if (declaration.is_default) {
            for (declarations) |*item| {
                if (item != declaration and item.kind == .function_decl and item.is_default and is(item.name, entry.key_ptr.*)) {
                    item.text = try std.mem.replaceOwned(u8, allocator, item.text, "export default function ", "declare function ");
                }
            }
            if (groups.get(entry.key_ptr.*)) |group| {
                for (group.items) |*item| {
                    if (item != declaration and item.kind == .function_decl and item.is_default and is(item.name, entry.key_ptr.*)) {
                        item.text = try std.mem.replaceOwned(u8, allocator, item.text, "export default function ", "declare function ");
                    }
                }
            }
        }
        var has_reserved = false;
        for (entry.value_ptr.order.items) |member_name| {
            if (isReservedVarName(member_name)) {
                has_reserved = true;
                break;
            }
        }
        var result = std.array_list.Managed(u8).init(allocator);
        const original = if (declaration.is_default) try std.mem.replaceOwned(u8, allocator, declaration.text, "export default function ", "declare function ") else declaration.text;
        try result.appendSlice(original);
        try result.appendSlice(if (declaration.is_exported and !declaration.is_default) "\nexport declare namespace " else "\ndeclare namespace ");
        try result.appendSlice(entry.key_ptr.*);
        try result.appendSlice(" {\n");
        for (entry.value_ptr.order.items) |member_name| {
            const types_list = entry.value_ptr.map.get(member_name).?;
            if (isReservedVarName(member_name)) {
                var alias = try std.fmt.allocPrint(allocator, "__dtsx_prop_{s}", .{member_name});
                while (entry.value_ptr.map.contains(alias)) {
                    alias = try std.fmt.allocPrint(allocator, "{s}_", .{alias});
                }
                try result.appendSlice("  let ");
                try result.appendSlice(alias);
                try result.appendSlice(": ");
                for (types_list.items, 0..) |value_type, i| {
                    if (i > 0) try result.appendSlice(" | ");
                    const parenthesize = types_list.items.len > 1 and std.mem.indexOf(u8, value_type, "=>") != null;
                    if (parenthesize) try result.append('(');
                    try result.appendSlice(value_type);
                    if (parenthesize) try result.append(')');
                }
                try result.appendSlice(";\n  export { ");
                try result.appendSlice(alias);
                try result.appendSlice(" as ");
                try result.appendSlice(member_name);
                try result.appendSlice(" };\n");
            } else {
                try result.appendSlice(if (has_reserved) "  export let " else "  let ");
                try result.appendSlice(member_name);
                try result.appendSlice(": ");
                for (types_list.items, 0..) |value_type, i| {
                    if (i > 0) try result.appendSlice(" | ");
                    const parenthesize = types_list.items.len > 1 and std.mem.indexOf(u8, value_type, "=>") != null;
                    if (parenthesize) try result.append('(');
                    try result.appendSlice(value_type);
                    if (parenthesize) try result.append(')');
                }
                try result.appendSlice(";\n");
            }
        }
        try result.append('}');
        if (declaration.is_default) {
            try result.appendSlice("\nexport default ");
            try result.appendSlice(entry.key_ptr.*);
            try result.append(';');
        }
        declaration.text = try result.toOwnedSlice();
    }
}

fn checkAllocations(backing: Allocator) !void {
    var arena = std.heap.ArenaAllocator.init(backing);
    defer arena.deinit();
    const allocator = arena.allocator();
    var declarations = [_]Declaration{.{ .kind = .function_decl, .name = "read", .text = "export declare function read(): number;", .is_exported = true }};
    var candidates = std.StringHashMap(Declaration).init(allocator);
    try candidates.put("version", .{ .kind = .variable_decl, .name = "version", .value = "'ready'" });
    try candidates.put("makeVersion", .{ .kind = .function_decl, .name = "makeVersion", .text = "declare function makeVersion(): string;" });
    var groups: std.StringHashMapUnmanaged(std.array_list.Managed(Declaration)) = .empty;
    const source = "export function read(): number { return 7 } read.version = version; read.value = makeVersion(); read.reset = (value: number): number => value;";
    const tokens = try syntax.tokenizeDeclarationSyntax(allocator, source);
    try attach(allocator, source, tokens, &declarations, &candidates, &groups);
    try std.testing.expect(std.mem.indexOf(u8, declarations[0].text, "export declare namespace read") != null);
    try std.testing.expect(std.mem.indexOf(u8, declarations[0].text, "let version: string;") != null);
    try std.testing.expect(std.mem.indexOf(u8, declarations[0].text, "let reset:") != null);
    try std.testing.expect(std.mem.indexOf(u8, declarations[0].text, "ReturnType<typeof makeVersion>") != null);
}

test "function properties propagate backing allocation failures" {
    try checkAllocations(std.testing.allocator);
    try std.testing.checkAllAllocationFailures(std.testing.allocator, checkAllocations, .{});
}

fn assignedType(allocator: Allocator, expression: []const u8, bindings: *const std.StringHashMap(*Declaration), overloaded: *const std.StringHashMap(void), depth: usize) ![]const u8 {
    const value = std.mem.trim(u8, expression, " \t\r\n");
    if (bindings.get(value)) |binding| {
        if (binding.kind == .variable_decl and depth < 64) {
            if (binding.type_annotation.len > 0) return if (is(binding.type_annotation, "unique symbol")) std.fmt.allocPrint(allocator, "typeof {s}", .{value}) else binding.type_annotation;
            if (binding.value.len > 0) return assignedType(allocator, binding.value, bindings, overloaded, depth + 1);
        }
    }
    const inferred = try inference.inferNarrowType(allocator, value, false, false, 0);
    if (!is(inferred, "unknown")) return inferred;
    const tokens = try syntax.tokenizeDeclarationSyntax(allocator, value);
    defer allocator.free(tokens);
    if (tokens.len >= 3 and tokens[0].kind == .word and is(text(value, tokens, 1), "(") and value[value.len - 1] == ')') {
        var nesting: usize = 0;
        var closing: ?usize = null;
        for (tokens[1..], 1..) |_, index| {
            const token = text(value, tokens, index);
            if (is(token, "(")) nesting += 1 else if (is(token, ")")) {
                nesting -= 1;
                if (nesting == 0) {
                    closing = index;
                    break;
                }
            }
        }
        if (closing == null or closing.? != tokens.len - 1) return inferred;
        const name = text(value, tokens, 0);
        if (bindings.get(name)) |callee| {
            if (callee.kind == .function_decl and callee.generics.len == 0 and !overloaded.contains(name)) return std.fmt.allocPrint(allocator, "ReturnType<typeof {s}>", .{name});
        }
    }
    if (isEntityNameTokens(value, tokens)) return std.fmt.allocPrint(allocator, "typeof {s}", .{value});
    return inferred;
}
