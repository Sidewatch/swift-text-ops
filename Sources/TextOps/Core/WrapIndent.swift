//
//  WrapIndent.swift
//  TextOps
//
//  The column the rows a long line wraps onto start at: under the line's own text.
//
//  Created by David Sherlock on 12/10/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Where the rows a long line soft-wraps onto start, in columns, so a wrapped line keeps its place
/// in the indentation around it instead of running back to the margin.
public enum WrapIndent {
    /// The most characters read from the start of a line. A line indented further than this is
    /// answered for the part read; an editor asks once per wrapped row, so the read stays short.
    public static let scanLimit = 512

    /// The column the continuation rows of the line starting at `start` begin at: the width of its
    /// leading spaces and tabs (a tab runs to the next multiple of `tabWidth`), and, with
    /// `markdownLists`, the column a list item's text starts at (`- ` adds 2, `10. ` adds 4). A
    /// task's box is not counted: its text continues under the box, where Shift-Return puts it too.
    /// Zero for a line that starts at the margin, or a `start` outside `text`.
    public static func column(ofLineAt start: Int, in text: NSString, tabWidth: Int, markdownLists: Bool = false) -> Int {
        guard start >= 0, start < text.length else { return 0 }
        let end = min(text.length, start + scanLimit)
        let tab = max(1, tabWidth)
        var column = 0
        var at = start
        while at < end {
            let unit = text.character(at: at)
            if unit == 0x20 { column += 1 } else if unit == 0x09 { column = (column / tab + 1) * tab } else { break }
            at += 1
        }
        return markdownLists ? column + listMarkerWidth(at: at, in: text, end: end) : column
    }

    /// The width of the list marker at `at` with its one space (`- `, `* `, `+ `, `12. `), or zero
    /// when the line's text does not start with one. The markers are `MarkdownFormatting`'s.
    private static func listMarkerWidth(at: Int, in text: NSString, end: Int) -> Int {
        guard at < end else { return 0 }
        func isSpace(_ i: Int) -> Bool { i < end && text.character(at: i) == 0x20 }
        let first = text.character(at: at)
        if first == 0x2D || first == 0x2A || first == 0x2B { return isSpace(at + 1) ? 2 : 0 }  // - * +
        var digits = 0
        while at + digits < end, (0x30...0x39).contains(text.character(at: at + digits)) { digits += 1 }
        guard digits > 0, at + digits < end, text.character(at: at + digits) == 0x2E, isSpace(at + digits + 1) else { return 0 }
        return digits + 2
    }
}
