//
//  CSSColorScanner.swift
//  TextOps
//
//  Finds the colour literals in a stretch of text, with the context rules that keep
//  issue numbers, ids and class names from reading as colours.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Finds CSS colour literals in text, for an editor that marks them and edits them.
///
/// What counts, given the options a host picks per language:
///
/// - **`rgb()`, `rgba()`, `hsl()`, `hsla()`, `hwb()`** anywhere, when the arguments parse by the
///   CSS Color 4 grammar (``CSSColorParser``): `rgb(r, g, b)` in a JavaScript object is a colour,
///   `rgb(x, y, z)` with variables is not.
/// - **`#hex`** of 3, 4, 6 or 8 digits, never after a letter, digit, `_` or `&` (`&#123;` is an
///   HTML entity) nor before one or a `-` (`#edd-table` is an id). In a stylesheet (`namedColors`)
///   never in a selector: `#add {` and `#fed:hover` are ids (a `{` comes before any `;` or `}`). With `bareHex` off (everywhere but stylesheets and markup, where
///   `#` opens comments, ids and issue numbers) only a literal right after a quote counts:
///   `"#ff0000"` in Swift or JSON does, `fixes #123` does not.
/// - **Named colours** only with `namedColors` (stylesheets), and only in a declaration's value:
///   the nearest `:`, `{`, `;` or `}` before the word on its line is a `:`, outside a quoted
///   string and outside a comment (`isInComment`), and the word is not part of a longer name (`.red`, `--red`, `$red`, `red-text`,
///   `red(`, a map key `red:`). `color: red` and `$brand: tomato` count; `.red {}`, `a:hover`,
///   `@include tint(red)` do not.
public enum CSSColorScanner {

    /// The literals inside `range` of `text`, in order. Characters outside the range are read
    /// for context only (the quote before a hex, the colon before a name).
    public static func literals(in text: NSString, range: NSRange, bareHex: Bool, namedColors: Bool) -> [CSSColorLiteral] {
        guard range.length > 0, NSMaxRange(range) <= text.length else { return [] }
        var found: [CSSColorLiteral] = []
        candidates.enumerateMatches(in: text as String, range: range) { m, _, _ in
            guard let r = m?.range, let literal = accept(r, in: text, bareHex: bareHex, namedColors: namedColors) else { return }
            found.append(literal)
        }
        return found
    }

    /// The literal at `index` (a caret, or the character under the pointer): one whose range
    /// contains it or ends at it, searched on its line.
    public static func literal(at index: Int, in text: NSString, bareHex: Bool, namedColors: Bool) -> CSSColorLiteral? {
        guard index >= 0, index <= text.length, text.length > 0 else { return nil }
        let line = text.lineRange(for: NSRange(location: min(index, text.length - 1), length: 0))
        // A very long line (minified CSS) is searched only around the index.
        let window = 400
        let lo = max(line.location, index - window), hi = min(NSMaxRange(line), index + window)
        return literals(in: text, range: NSRange(location: lo, length: hi - lo), bareHex: bareHex, namedColors: namedColors)
            .first { $0.range.location <= index && index <= NSMaxRange($0.range) }
    }

    // MARK: - Candidates

    /// Hex runs, colour functions without nested parentheses, and words (names are checked
    /// against the table, so a word costs one lookup).
    private static let candidates = try! NSRegularExpression(
        pattern: #"#[0-9A-Fa-f]{3,8}(?![0-9A-Za-z_\-])|(?i:rgba?|hsla?|hwb)\([^()\n]{0,120}\)|[A-Za-z]{3,20}"#)

    private static func accept(_ r: NSRange, in text: NSString, bareHex: Bool, namedColors: Bool) -> CSSColorLiteral? {
        let token = text.substring(with: r)
        let before = r.location > 0 ? text.character(at: r.location - 1) : 0
        if token.hasPrefix("#") {
            guard isHexStart(before, bareHex: bareHex), !(namedColors && isInSelector(r, in: text)) else { return nil }
        } else if token.hasSuffix(")") {
            guard !isNameCharacter(before) else { return nil }
        } else {
            guard namedColors, CSSNamedColors.color(named: token) != nil, isNamedColorInValue(r, in: text) else { return nil }
        }
        guard let (color, notation) = CSSColorParser.parse(token) else { return nil }
        return CSSColorLiteral(range: r, color: color, notation: notation)
    }

    // MARK: - Context

    private static func isHexStart(_ before: unichar, bareHex: Bool) -> Bool {
        if bareHex { return !isWordCharacter(before) && before != amp }
        return before == quote || before == apostrophe || before == backtick
    }

    /// Whether a stylesheet's `#…` is part of a selector (`#add {`, `#fed:hover,`) rather than a
    /// value: reading on, a `{` comes before any `;` or `}`. Read forward, not back, so a value
    /// spread over lines (a gradient, a shadow list) still counts; at most 2,000 characters.
    private static func isInSelector(_ r: NSRange, in text: NSString) -> Bool {
        var i = NSMaxRange(r)
        let end = min(text.length, i + 2000)
        while i < end {
            switch text.character(at: i) {
            case openBrace: return true
            case semicolon, closeBrace: return false
            default: i += 1
            }
        }
        return false
    }

    /// A named colour in a declaration's value: see the type's documentation.
    private static func isNamedColorInValue(_ r: NSRange, in text: NSString) -> Bool {
        let before = r.location > 0 ? text.character(at: r.location - 1) : 0
        let after = NSMaxRange(r) < text.length ? text.character(at: NSMaxRange(r)) : 0
        guard !isNameCharacter(before), ![dot, hash, dollar, at, amp, percent].contains(before) else { return false }
        guard !isNameCharacter(after), after != openParen, after != colon else { return false }
        guard !isInComment(at: r.location, in: text) else { return false }
        var quotes = 0
        var i = r.location - 1
        while i >= 0 {
            let c = text.character(at: i)
            if c == newline || c == carriageReturn || c == openBrace || c == semicolon || c == closeBrace { return false }
            if c == quote || c == apostrophe { quotes += 1 }
            if c == colon { return quotes % 2 == 0 }
            i -= 1
        }
        return false
    }

    /// Whether `index` is inside a comment, read from its own line: after an unclosed `/*`, after a
    /// `//` (SCSS and Less; not the `//` of `http://`), or on a line that starts with `*`, the way a
    /// block comment's middle lines are written. A name in prose (`/* Note: grey until … */`) is
    /// not a colour.
    static func isInComment(at index: Int, in text: NSString) -> Bool {
        var start = index
        while start > 0, text.character(at: start - 1) != newline, text.character(at: start - 1) != carriageReturn { start -= 1 }
        var i = start
        while i < index, text.character(at: i) == 0x20 || text.character(at: i) == 0x09 { i += 1 }
        var inComment = i < index && text.character(at: i) == star
        while i + 1 < index {
            let c = text.character(at: i), next = text.character(at: i + 1)
            if inComment, c == star, next == slash {
                inComment = false
                i += 2
            } else if !inComment, c == slash, next == star {
                inComment = true
                i += 2
            } else if !inComment, c == slash, next == slash, i == 0 || text.character(at: i - 1) != colon {
                return true
            } else {
                i += 1
            }
        }
        return inComment
    }

    private static func isWordCharacter(_ c: unichar) -> Bool {
        (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F
    }

    /// A character that continues a CSS or code identifier: a word character or `-`.
    private static func isNameCharacter(_ c: unichar) -> Bool { isWordCharacter(c) || c == hyphen }

    private static let quote: unichar = 0x22, apostrophe: unichar = 0x27, backtick: unichar = 0x60
    private static let amp: unichar = 0x26, dot: unichar = 0x2E, hash: unichar = 0x23, dollar: unichar = 0x24
    private static let at: unichar = 0x40, percent: unichar = 0x25, hyphen: unichar = 0x2D, colon: unichar = 0x3A
    private static let openParen: unichar = 0x28, openBrace: unichar = 0x7B, closeBrace: unichar = 0x7D
    private static let semicolon: unichar = 0x3B, newline: unichar = 0x0A, carriageReturn: unichar = 0x0D
    private static let star: unichar = 0x2A, slash: unichar = 0x2F
}
