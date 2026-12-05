const std = @import("std");

pub const KeyConstant = union(enum) { text: []const u8, number: f64, symbol };
/// Source binding snapshot shared by computed-key and property inference.
pub const KeyConstants = struct {
    values: std.StringHashMap(KeyConstant),
    mutable_binding_types: std.StringHashMap([]const u8),

    pub fn init(allocator: std.mem.Allocator) KeyConstants {
        return .{ .values = .init(allocator), .mutable_binding_types = .init(allocator) };
    }
    pub fn deinit(self: *KeyConstants) void {
        self.values.deinit();
        self.mutable_binding_types.deinit();
    }
    pub fn clone(self: *const KeyConstants) !KeyConstants {
        var result = KeyConstants{ .values = try self.values.clone(), .mutable_binding_types = undefined };
        errdefer result.values.deinit();
        result.mutable_binding_types = try self.mutable_binding_types.clone();
        return result;
    }
    pub fn get(self: *const KeyConstants, name: []const u8) ?KeyConstant {
        return self.values.get(name);
    }
    pub fn put(self: *KeyConstants, name: []const u8, value: KeyConstant) !void {
        try self.values.put(name, value);
    }
    pub fn remove(self: *KeyConstants, name: []const u8) bool {
        return self.values.remove(name);
    }
};

/// Declaration kinds matching the TypeScript scanner output
pub const DeclarationKind = enum {
    import_decl,
    export_decl,
    function_decl,
    variable_decl,
    interface_decl,
    type_decl,
    class_decl,
    enum_decl,
    module_decl,
    namespace_decl,
    unknown_decl,

    pub fn toString(self: DeclarationKind) []const u8 {
        return switch (self) {
            .import_decl => "import",
            .export_decl => "export",
            .function_decl => "function",
            .variable_decl => "variable",
            .interface_decl => "interface",
            .type_decl => "type",
            .class_decl => "class",
            .enum_decl => "enum",
            .module_decl => "module",
            .namespace_decl => "namespace",
            .unknown_decl => "unknown",
        };
    }
};

/// A single declaration extracted from TypeScript source.
/// `text` contains the pre-built DTS output for this declaration.
/// `name_slice` and other slices point into the original source buffer.
pub const Declaration = struct {
    kind: DeclarationKind,
    /// Name of the declaration (slice into source or allocated)
    name: []const u8 = "",
    /// Pre-built DTS text for this declaration (owned, allocated)
    text: []const u8 = "",
    /// Whether this declaration is exported
    is_exported: bool = false,
    /// Whether this is a default export
    is_default: bool = false,
    /// Whether this is type-only (for imports/exports)
    is_type_only: bool = false,
    /// Whether this is a side-effect import
    is_side_effect: bool = false,
    /// Module source for imports (e.g., 'node:fs')
    source_module: []const u8 = "",
    /// Leading comments (JSDoc, block, single-line)
    leading_comments: ?[]const []const u8 = null,
    /// Start position in source
    start: usize = 0,
    /// End position in source
    end: usize = 0,
    /// Whether this function had a body (for overload detection)
    has_body: bool = false,
    /// Initializer text for variable declarations
    value: []const u8 = "",
    /// Original initializer offset, excluding annotation and assignment token.
    initializer_start: usize = 0,
    /// Eligible string/number constant syntax at this initializer's source site.
    computed_key_constants: ?*const KeyConstants = null,
    /// Type annotation text
    type_annotation: []const u8 = "",
    /// Inferred identity of a known value, separate from a source annotation.
    inferred_type: []const u8 = "",
    /// Deferred diagnostic; unused private declarations need not be emitted.
    inference_error: enum { none, unsupported_value_flow } = .none,
    /// Quoted modules and global augmentations bind no top-level local name.
    module_form: enum { none, namespace, identifier, quoted, global } = .none,
    /// Preserve an explicit public annotation instead of narrowing from its initializer
    preserve_type_annotation: bool = false,
    /// Whether this is async
    is_async: bool = false,
    /// Whether this is a generator
    is_generator: bool = false,
    /// Modifiers like ['const', 'const assertion'], ['abstract']
    modifiers: ?[]const []const u8 = null,
    /// Generics text
    generics: []const u8 = "",
    /// Extends clause
    extends_clause: []const u8 = "",
    /// Implements list
    implements_list: ?[]const []const u8 = null,
    /// Cached parsed import (heap/arena-allocated only on import declarations to keep Declaration compact)
    parsed_import: ?*const ParsedImport = null,
};

/// Parsed import statement for filtering/sorting
pub const ParsedImport = struct {
    default_name: ?[]const u8 = null,
    named_items: []const []const u8 = &.{},
    source: []const u8 = "",
    is_type_only: bool = false,
    is_namespace: bool = false,
    is_import_equals: bool = false,
    namespace_name: ?[]const u8 = null,
    /// Pre-resolved item names (type/as stripped) for fast filtering
    resolved_items: []const []const u8 = &.{},
    /// Local binding names parallel to `named_items` (avoids re-parsing in emitter)
    named_locals: []const []const u8 = &.{},
    /// Trailing import attributes clause (`with { ... }` or `assert { ... }`)
    attributes: []const u8 = "",
};

/// Constructor parameter modifiers (hoisted to avoid per-call allocation)
pub const PARAM_MODIFIERS = [_][]const u8{
    "public",
    "protected",
    "private",
    "readonly",
    "override",
};

test "DeclarationKind toString" {
    try std.testing.expectEqualStrings("function", DeclarationKind.function_decl.toString());
    try std.testing.expectEqualStrings("import", DeclarationKind.import_decl.toString());
}
