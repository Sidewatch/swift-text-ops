//
//  AutoClose.swift
//  TextOps
//
//  The auto-close decision for one typed character — pure, so an editor can pin every rule
//  without a text view.
//
//  Created by David Sherlock on 9/5/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// The auto-close decision for one typed character, pure so every rule is testable:
///  - an opener pairs only before nothing, whitespace or a closer (`(foo` never becomes `()foo`);
///  - a closer typed onto the same closer steps over it;
///  - a quote never pairs next to a word character (`don't`), and quote pairing can be switched
///    off wholesale for prose; Backspace between an empty pair removes both;
///  - an opener, a quote or one of the caller's marks typed over a selection wraps it, unless the
///    selection holds no letter or digit: punctuation or space under a delimiter is being replaced.
/// Pairing at a caret and wrapping a selection are separate switches, so an editor can wrap
/// selections while it leaves ordinary typing alone.
public enum AutoClose {
    /// What the editor does with the typed character.
    public enum Action: Equatable, Sendable {
        /// Inserts both characters with the caret between them.
        case insertPair(open: String, close: String)
        /// Surrounds the selection with the pair.
        case wrap(open: String, close: String)
        /// Moves the caret past the identical closer instead of typing another.
        case stepOver
        /// Types the character as usual.
        case passThrough
    }

    /// The bracket pairs, opener to closer.
    public static let brackets: [Character: Character] = ["(": ")", "[": "]", "{": "}"]
    /// The quote characters, each its own closer.
    public static let quotes: Set<Character> = ["\"", "'", "`"]

    /// Marks Markdown wraps a selection in besides brackets and quotes: emphasis and strikethrough.
    /// Typed twice they double (`**bold**`, `~~struck~~`), because a wrap keeps the text selected.
    public static let markdownMarks: Set<Character> = ["*", "_", "~"]

    /// What to do when `typed` lands at `range` (a caret, or a selection to wrap) in `text`.
    ///
    /// `pairs` is the caret half (pairing and stepping over), `wraps` the selection half; either
    /// off passes its keystrokes through. `allowQuotes` is about pairing alone: a quote always
    /// wraps a selection. `marks` are further characters that wrap a selection, each its own closer.
    public static func decide(
        typed: String, in text: NSString, at range: NSRange, allowQuotes: Bool,
        pairs: Bool = true, wraps: Bool = true, marks: Set<Character> = []
    ) -> Action {
        guard typed.count == 1, let ch = typed.first else { return .passThrough }
        let loc = min(range.location, text.length)
        let end = min(NSMaxRange(range), text.length)
        if end > loc {
            guard wraps, let close = wrapCloser(for: ch, marks: marks),
                holdsWord(text.substring(with: NSRange(location: loc, length: end - loc)))
            else { return .passThrough }
            return .wrap(open: String(ch), close: String(close))
        }
        guard pairs else { return .passThrough }
        let prev: Character? = loc > 0 ? Character(text.substring(with: NSRange(location: loc - 1, length: 1))) : nil
        let next: Character? = end < text.length ? Character(text.substring(with: NSRange(location: end, length: 1))) : nil
        func isWord(_ c: Character?) -> Bool { c.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false }
        func opensBefore(_ c: Character?) -> Bool {
            guard let c else { return true }
            return c.isWhitespace || c.isNewline || ")]};,".contains(c)
        }
        if let close = brackets[ch] {
            return opensBefore(next) ? .insertPair(open: String(ch), close: String(close)) : .passThrough
        }
        if brackets.values.contains(ch) {
            return next == ch ? .stepOver : .passThrough
        }
        if allowQuotes, quotes.contains(ch) {
            if next == ch { return .stepOver }
            if isWord(prev) || isWord(next) { return .passThrough }
            return opensBefore(next) ? .insertPair(open: String(ch), close: String(ch)) : .passThrough
        }
        return .passThrough
    }

    /// The closer a selection gets when `ch` is typed over it: a bracket's partner, or the
    /// character itself for a quote or one of `marks`; nil for a character that wraps nothing.
    private static func wrapCloser(for ch: Character, marks: Set<Character>) -> Character? {
        if let close = brackets[ch] { return close }
        return quotes.contains(ch) || marks.contains(ch) ? ch : nil
    }

    /// Whether `selection` holds a letter or a digit. One that does not (a stray quote, a
    /// bracket, spaces) is being replaced by the delimiter typed over it, not wrapped.
    private static func holdsWord(_ selection: String) -> Bool {
        selection.contains { $0.isLetter || $0.isNumber }
    }

    /// True when the caret sits between an empty pair this engine would have made, so a
    /// Backspace should remove both.
    public static func deletesPair(in text: NSString, at caret: Int) -> Bool {
        guard caret > 0, caret < text.length else { return false }
        let prev = Character(text.substring(with: NSRange(location: caret - 1, length: 1)))
        let next = Character(text.substring(with: NSRange(location: caret, length: 1)))
        if let close = brackets[prev] { return next == close }
        return quotes.contains(prev) && next == prev
    }
}
