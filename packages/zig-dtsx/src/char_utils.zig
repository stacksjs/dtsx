/// Character constants and classification functions for the TypeScript scanner.
/// Direct port of scanner.ts lines 9-49.

// Character code constants for fast comparison
pub const CH_SPACE: u8 = 32;
pub const CH_TAB: u8 = 9;
pub const CH_LF: u8 = 10;
pub const CH_CR: u8 = 13;
pub const CH_SLASH: u8 = 47;
pub const CH_STAR: u8 = 42;
pub const CH_SQUOTE: u8 = 39;
pub const CH_DQUOTE: u8 = 34;
pub const CH_BACKTICK: u8 = 96;
pub const CH_BACKSLASH: u8 = 92;
pub const CH_LBRACE: u8 = 123;
pub const CH_RBRACE: u8 = 125;
pub const CH_LPAREN: u8 = 40;
pub const CH_RPAREN: u8 = 41;
pub const CH_LBRACKET: u8 = 91;
pub const CH_RBRACKET: u8 = 93;
pub const CH_LANGLE: u8 = 60;
pub const CH_RANGLE: u8 = 62;
pub const CH_SEMI: u8 = 59;
pub const CH_COLON: u8 = 58;
pub const CH_EQUAL: u8 = 61;
pub const CH_COMMA: u8 = 44;
pub const CH_DOT: u8 = 46;
pub const CH_QUESTION: u8 = 63;
pub const CH_HASH: u8 = 35;
pub const CH_AT: u8 = 64;
pub const CH_DOLLAR: u8 = 36;
pub const CH_UNDERSCORE: u8 = 95;
pub const CH_EXCL: u8 = 33;
pub const CH_PIPE: u8 = 124;
pub const CH_AMP: u8 = 38;
pub const CH_CARET: u8 = 94;
pub const CH_TILDE: u8 = 126;
pub const CH_PLUS: u8 = 43;
pub const CH_MINUS: u8 = 45;
pub const CH_PERCENT: u8 = 37;

pub const CH_BOM: u16 = 0xFEFF;

/// Check if a character is whitespace (space, tab, LF, CR)
pub inline fn isWhitespace(ch: u8) bool {
    return ch == CH_SPACE or ch == CH_TAB or ch == CH_LF or ch == CH_CR;
}

/// Check if a character can start an identifier (A-Z, a-z, _, $, or >127 for Unicode)
pub inline fn isIdentStart(ch: u8) bool {
    return (ch >= 'A' and ch <= 'Z') or (ch >= 'a' and ch <= 'z') or ch == CH_UNDERSCORE or ch == CH_DOLLAR or ch > 127;
}

/// Check if a character can continue an identifier (isIdentStart + 0-9)
pub inline fn isIdentChar(ch: u8) bool {
    return isIdentStart(ch) or (ch >= '0' and ch <= '9');
}

/// End of a `//` comment whose text starts at `from`: the next LF or CR (a
/// lone CR is a line terminator too), or the end of `source`.
pub inline fn lineCommentEnd(source: []const u8, from: usize) usize {
    if (from >= source.len) return source.len;
    const lf_vec: @Vector(16, u8) = @splat(CH_LF);
    const cr_vec: @Vector(16, u8) = @splat(CH_CR);
    var i = from;
    while (i + 16 <= source.len) {
        const chunk: @Vector(16, u8) = source[i..][0..16].*;
        const match_mask = (chunk == lf_vec) | (chunk == cr_vec);
        if (@reduce(.Or, match_mask)) {
            const bits: u16 = @bitCast(match_mask);
            return i + @ctz(bits);
        }
        i += 16;
    }
    while (i < source.len) : (i += 1) {
        const c = source[i];
        if (c == CH_LF or c == CH_CR) return i;
    }
    return source.len;
}

/// Check if a character is a digit (0-9)
pub inline fn isDigit(ch: u8) bool {
    return ch >= '0' and ch <= '9';
}

/// Return whether the byte at `index` is escaped by an odd run of backslashes.
pub fn isEscaped(source: []const u8, index: usize) bool {
    if (index == 0 or index > source.len) return false;
    var slash_count: usize = 0;
    var cursor = index;
    while (cursor > 0 and source[cursor - 1] == CH_BACKSLASH) : (cursor -= 1) slash_count += 1;
    return slash_count % 2 == 1;
}

/// Find needle in haystack starting from start position.
/// For single-byte needles, uses 16-byte SIMD. For multi-byte needles, uses
/// 2-byte SIMD (simultaneously matching needle[0] and needle[len - 1]) so
/// rare-pair matches avoid false-positive verification storms.
pub inline fn indexOf(haystack: []const u8, needle: []const u8, start: usize) ?usize {
    if (needle.len == 0) return if (start <= haystack.len) start else null;
    if (start + needle.len > haystack.len) return null;
    if (needle.len == 1) return indexOfChar(haystack, needle[0], start);
    const first = needle[0];
    const last_off = needle.len - 1;
    const last = needle[last_off];
    const search = haystack[start..];
    const v_first: @Vector(16, u8) = @splat(first);
    const v_last: @Vector(16, u8) = @splat(last);
    var i: usize = 0;
    while (i + last_off + 16 <= search.len) {
        const c0: @Vector(16, u8) = search[i..][0..16].*;
        const c1: @Vector(16, u8) = search[i + last_off ..][0..16].*;
        const both = (c0 == v_first) & (c1 == v_last);
        if (@reduce(.Or, both)) {
            var bits: u16 = @bitCast(both);
            while (bits != 0) {
                const off = @ctz(bits);
                const pos = i + off;
                if (needle.len == 2 or std.mem.eql(u8, search[pos + 1 ..][0 .. needle.len - 2], needle[1 .. needle.len - 1])) {
                    return start + pos;
                }
                bits &= bits - 1;
            }
        }
        i += 16;
    }
    while (i + needle.len <= search.len) : (i += 1) {
        if (search[i] == first and search[i + last_off] == last and
            (needle.len == 2 or std.mem.eql(u8, search[i + 1 ..][0 .. needle.len - 2], needle[1 .. needle.len - 1])))
        {
            return start + i;
        }
    }
    return null;
}

/// Find a single byte in haystack starting from start position.
/// Uses SIMD to scan 16 bytes at a time for the target character.
pub inline fn indexOfChar(haystack: []const u8, needle: u8, start: usize) ?usize {
    if (start >= haystack.len) return null;
    const search = haystack[start..];
    // SIMD fast path: scan 16 bytes at a time
    var i: usize = 0;
    while (i + 16 <= search.len) {
        const chunk: @Vector(16, u8) = search[i..][0..16].*;
        const match_mask = chunk == @as(@Vector(16, u8), @splat(needle));
        if (@reduce(.Or, match_mask)) {
            const bits: u16 = @bitCast(match_mask);
            return start + i + @ctz(bits);
        }
        i += 16;
    }
    // Scalar fallback for remaining bytes
    while (i < search.len) : (i += 1) {
        if (search[i] == needle) return start + i;
    }
    return null;
}

/// Slice source[start..end) with leading/trailing whitespace trimmed
pub inline fn sliceTrimmed(source: []const u8, start_pos: usize, end_pos: usize) []const u8 {
    if (start_pos >= end_pos or start_pos >= source.len) return "";
    const safe_end = @min(end_pos, source.len);
    if (start_pos >= safe_end) return "";

    // Fast path: if endpoints are already non-whitespace, skip trim loops.
    // Most slices in TS source already have clean boundaries — this branch
    // dominates and is worth keeping out of any function call.
    const first = source[start_pos];
    const last = source[safe_end - 1];
    if (first != CH_SPACE and first != CH_TAB and first != CH_LF and first != CH_CR and
        last != CH_SPACE and last != CH_TAB and last != CH_LF and last != CH_CR)
    {
        return source[start_pos..safe_end];
    }

    var s = start_pos;
    var e = safe_end;
    while (s < e and isWhitespace(source[s])) s += 1;
    while (e > s and isWhitespace(source[e - 1])) e -= 1;
    return source[s..e];
}

/// Check if a string starts with a given prefix
pub inline fn startsWith(str: []const u8, prefix: []const u8) bool {
    if (str.len < prefix.len) return false;
    return std.mem.eql(u8, str[0..prefix.len], prefix);
}

/// Check if a string ends with a given suffix
pub inline fn endsWith(str: []const u8, suffix: []const u8) bool {
    if (str.len < suffix.len) return false;
    return std.mem.eql(u8, str[str.len - suffix.len ..], suffix);
}

/// Check if a string contains a substring
pub inline fn contains(str: []const u8, needle: []const u8) bool {
    return std.mem.indexOf(u8, str, needle) != null;
}

const std = @import("std");

// --- Tests ---
test "isWhitespace" {
    try std.testing.expect(isWhitespace(' '));
    try std.testing.expect(isWhitespace('\t'));
    try std.testing.expect(isWhitespace('\n'));
    try std.testing.expect(isWhitespace('\r'));
    try std.testing.expect(!isWhitespace('a'));
    try std.testing.expect(!isWhitespace('/'));
}

test "isIdentStart" {
    try std.testing.expect(isIdentStart('a'));
    try std.testing.expect(isIdentStart('Z'));
    try std.testing.expect(isIdentStart('_'));
    try std.testing.expect(isIdentStart('$'));
    try std.testing.expect(isIdentStart(200)); // Unicode
    try std.testing.expect(!isIdentStart('0'));
    try std.testing.expect(!isIdentStart(' '));
}

test "isIdentChar" {
    try std.testing.expect(isIdentChar('a'));
    try std.testing.expect(isIdentChar('0'));
    try std.testing.expect(isIdentChar('_'));
    try std.testing.expect(!isIdentChar(' '));
    try std.testing.expect(!isIdentChar(';'));
}

test "sliceTrimmed" {
    const src = "  hello  ";
    try std.testing.expectEqualStrings("hello", sliceTrimmed(src, 0, src.len));
    try std.testing.expectEqualStrings("hello", sliceTrimmed(src, 2, 7));
}

test "sliceTrimmed fast path: clean endpoints return zero-copy slice" {
    // After the inline + manual-whitespace-check rewrite the fast path must
    // still bypass the trim loops when the endpoints are non-whitespace.
    const src = "abc def";
    const out = sliceTrimmed(src, 0, src.len);
    try std.testing.expectEqualStrings("abc def", out);
    // Returned slice points into the same buffer (no copy).
    try std.testing.expect(out.ptr == src.ptr);
}

test "sliceTrimmed handles tabs, newlines, and CR" {
    try std.testing.expectEqualStrings("x", sliceTrimmed("\tx\n", 0, 3));
    try std.testing.expectEqualStrings("x", sliceTrimmed("\rx\r", 0, 3));
    try std.testing.expectEqualStrings("", sliceTrimmed("   ", 0, 3));
    try std.testing.expectEqualStrings("", sliceTrimmed("abc", 1, 1));
}

test "indexOf" {
    const s = "hello world";
    try std.testing.expectEqual(@as(?usize, 6), indexOf(s, "world", 0));
    try std.testing.expectEqual(@as(?usize, null), indexOf(s, "xyz", 0));
    try std.testing.expectEqual(@as(?usize, null), indexOf(s, "world", 7));
    try std.testing.expectEqual(@as(?usize, s.len), indexOf(s, "", s.len));
    try std.testing.expectEqual(@as(?usize, null), indexOf(s, "", s.len + 1));
}

test "isEscaped counts odd and even backslash runs" {
    try std.testing.expect(isEscaped("\\\"", 1));
    try std.testing.expect(!isEscaped("\\\\\"", 2));
    try std.testing.expect(isEscaped("\\\\\\\"", 3));
}

test "sliceTrimmed clamps an oversized end offset" {
    try std.testing.expectEqualStrings("value", sliceTrimmed(" value ", 0, 100));
    try std.testing.expectEqualStrings("", sliceTrimmed("value", 100, 101));
}

test "startsWith and endsWith" {
    try std.testing.expect(startsWith("export const", "export"));
    try std.testing.expect(!startsWith("import", "export"));
    try std.testing.expect(endsWith("hello world", "world"));
    try std.testing.expect(!endsWith("hello", "world"));
}
