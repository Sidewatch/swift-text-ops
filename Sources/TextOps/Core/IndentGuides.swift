//
//  IndentGuides.swift
//  TextOps
//
//  How many indent guides each line of a text shows, a blank line taking its from the text around it.
//
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// How many indent guides a line shows: one for each indent level its text starts inside, standing
/// at columns 0, `width`, 2 × `width` and so on.
///
/// A line with text is read from its own leading spaces and tabs. A blank line (empty, or nothing but
/// spaces and tabs) has no indent to read, so it takes its guides from the nearest lines with text
/// above and below it, and a guide runs unbroken through the blank lines inside a block:
/// - between two lines indented alike, their guides;
/// - between a shallower line and a deeper one, either way round, one more than the shallower line's
///   whole levels: under a line that opens a block and above the line that closes one, the block's;
/// - with text on one side only (the top or the bottom of the text), none.
///
/// Every line of a blank run gets the same answer. A run longer than ``blankRunLimit`` lines shows
/// none, so one line's answer never reads more than that many lines each way.
///
/// Because a blank line's guides are its neighbours', an edit changes them on lines it did not touch:
/// ``linesToRedraw(afterEditing:in:index:width:)`` names those.
public enum IndentGuides {
    /// How many characters of a line are read for its indent; a line that is all whitespace that far
    /// counts as text indented that far.
    public static let scanLimit = 512

    /// The longest run of blank lines that still carries guides.
    public static let blankRunLimit = 1_000

    /// The width in columns of 1-based `line`'s leading spaces and tabs, a tab running to the next
    /// multiple of `width`. Nil for a blank line, and for a line past either end of `index`.
    public static func columns(ofLine line: Int, in text: NSString, index: LineStartIndex, width: Int) -> Int? {
        guard let start = index.start(ofLine: line) else { return nil }
        let width = max(1, width)
        let end = min(index.start(ofLine: line + 1) ?? text.length, text.length)
        let stop = min(end, start + scanLimit)
        var columns = 0
        var offset = start
        while offset < stop {
            switch text.character(at: offset) {
            case 0x20: columns += 1
            case 0x09: columns = (columns / width + 1) * width
            case 0x0A, 0x0D, 0x85, 0x2028, 0x2029: return nil
            default: return columns
            }
            offset += 1
        }
        return stop < end ? columns : nil
    }

    /// The guides on a line whose text starts `columns` in: one for each indent level begun.
    public static func levels(columns: Int, width: Int) -> Int {
        let width = max(1, width)
        return (max(0, columns) + width - 1) / width
    }

    /// The guides on a blank line whose nearest lines with text are indented `above` and `below`
    /// columns, nil where the text ends before one is found.
    public static func levels(blankBetween above: Int?, and below: Int?, width: Int) -> Int {
        guard let above, let below else { return 0 }
        if above == below { return levels(columns: below, width: width) }
        return 1 + min(above, below) / max(1, width)
    }

    /// The run holding 1-based `line` and the guides each of its lines shows: a line with text is a
    /// run of itself, a blank line is one of the blank lines around it. A run longer than
    /// ``blankRunLimit`` comes back as the part of it that was read, showing none.
    public static func run(around line: Int, in text: NSString, index: LineStartIndex, width: Int) -> IndentGuideRun {
        if let own = columns(ofLine: line, in: text, index: index, width: width) {
            return IndentGuideRun(lines: line...line, levels: levels(columns: own, width: width))
        }
        guard line >= 1, line <= index.count else { return IndentGuideRun(lines: line...line, levels: 0) }
        var first = line
        var above: Int?
        while above == nil, first > 1, line - first < blankRunLimit {
            above = columns(ofLine: first - 1, in: text, index: index, width: width)
            if above == nil { first -= 1 }
        }
        var last = line
        var below: Int?
        while below == nil, last < index.count, last - line < blankRunLimit {
            below = columns(ofLine: last + 1, in: text, index: index, width: width)
            if below == nil { last += 1 }
        }
        let carried = last - first < blankRunLimit ? levels(blankBetween: above, and: below, width: width) : 0
        return IndentGuideRun(lines: first...last, levels: carried)
    }

    /// The guide of the block the caret on 1-based `line` is in, or nil where the caret is in no block
    /// (the line VS Code and Zed draw brighter):
    /// - on a line that opens a block (the next line with text is indented deeper), that block's guide,
    ///   from the line below;
    /// - on a line that closes one (the line with text above is deeper), the guide of the block above;
    /// - otherwise the innermost guide the line itself shows.
    /// The block runs up and down while its lines show that guide (a blank line showing the guides the
    /// text around it carries), at most `limit` lines each way from where it starts.
    public static func active(
        at line: Int, in text: NSString, index: LineStartIndex, width: Int, limit: Int = 2_000
    ) -> ActiveIndentGuide? {
        guard line >= 1, line <= index.count else { return nil }
        let own = run(around: line, in: text, index: index, width: width)
        let mine = own.levels
        if own.lines.upperBound < index.count {
            let next = run(around: own.lines.upperBound + 1, in: text, index: index, width: width)
            if next.levels > mine, columns(ofLine: line, in: text, index: index, width: width) != nil {
                return block(level: mine, from: own.lines.upperBound + 1, upward: false, in: text, index: index, width: width, limit: limit)
            }
        }
        if own.lines.lowerBound > 1, columns(ofLine: line, in: text, index: index, width: width) != nil {
            let previous = run(around: own.lines.lowerBound - 1, in: text, index: index, width: width)
            if previous.levels > mine {
                return block(level: mine, from: own.lines.lowerBound - 1, upward: true, in: text, index: index, width: width, limit: limit)
            }
        }
        guard mine > 0 else { return nil }
        let level = mine - 1
        let top = reach(level: level, from: line, step: -1, in: text, index: index, width: width, limit: limit)
        let bottom = reach(level: level, from: line, step: 1, in: text, index: index, width: width, limit: limit)
        return ActiveIndentGuide(level: level, lines: top...bottom)
    }

    /// The block of guide `level` that `start` is in, found from its first line (`upward` false) or
    /// its last (`upward` true).
    private static func block(
        level: Int, from start: Int, upward: Bool, in text: NSString, index: LineStartIndex, width: Int, limit: Int
    ) -> ActiveIndentGuide {
        let end = reach(level: level, from: start, step: upward ? -1 : 1, in: text, index: index, width: width, limit: limit)
        return ActiveIndentGuide(level: level, lines: upward ? end...start : start...end)
    }

    /// The furthest line from `start`, stepping by `step`, before a line that does not show guide
    /// `level`, read a run at a time and no further than `limit` lines.
    private static func reach(
        level: Int, from start: Int, step: Int, in text: NSString, index: LineStartIndex, width: Int, limit: Int
    ) -> Int {
        var furthest = start
        var next = start + step
        while next >= 1, next <= index.count, abs(next - start) <= limit {
            let r = run(around: next, in: text, index: index, width: width)
            guard r.levels > level else { break }
            furthest = step > 0 ? min(r.lines.upperBound, start + limit) : max(r.lines.lowerBound, start - limit)
            next = furthest + step
        }
        return furthest
    }

    /// The lines to draw again after an edit of `lines` (1-based, in the text as it now stands): the
    /// lines themselves and the blank runs that touch them, whose guides come from the text beside
    /// them. A text view redraws the lines an edit changed and no others.
    public static func linesToRedraw(
        afterEditing lines: ClosedRange<Int>, in text: NSString, index: LineStartIndex, width: Int
    ) -> ClosedRange<Int> {
        let first = min(max(1, lines.lowerBound), index.count)
        let last = min(max(first, lines.upperBound), index.count)
        var low = first
        if first > 1, columns(ofLine: first - 1, in: text, index: index, width: width) == nil {
            low = run(around: first - 1, in: text, index: index, width: width).lines.lowerBound
        }
        var high = last
        if last < index.count, columns(ofLine: last + 1, in: text, index: index, width: width) == nil {
            high = run(around: last + 1, in: text, index: index, width: width).lines.upperBound
        }
        return low...high
    }
}
