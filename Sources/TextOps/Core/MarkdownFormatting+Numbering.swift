//
//  MarkdownFormatting+Numbering.swift
//  TextOps
//
//  Numbered lists keep counting after an item is nested, moved, added or removed.
//
//  Created by David Sherlock on 12/10/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

extension MarkdownFormatting {

    /// The edit that renumbers the numbered lists in the list around `location`, or nil when
    /// every number is already right. Each group of siblings counts up from its first item's
    /// number; a nested group starts at 1; a group whose first two items share a number (the
    /// all-`1.` style) keeps that number throughout. A bullet between numbered siblings starts a
    /// new group. The list is the run of item lines, their indented continuation lines and the
    /// blank lines inside it; a plain unindented line ends it.
    public static func renumberList(in text: String, around location: Int) -> Edit? {
        renumberList(in: text, around: location, keeping: location)
    }

    /// `renumberList(in:around:)` with the selection following `caret` instead of `location`: an
    /// edit that empties its own line renumbers the list around the line after it.
    static func renumberList(in text: String, around location: Int, keeping caret: Int) -> Edit? {
        let ns = text as NSString
        guard location >= 0, location <= ns.length, let block = listBlock(in: ns, around: location) else { return nil }
        let edited = ns.lineRange(for: NSRange(location: location, length: 0)).location
        let changes = numberChanges(in: ns, block: block, edited: edited)
        guard !changes.isEmpty else { return nil }
        let first = changes[0].range.location, last = NSMaxRange(changes[changes.count - 1].range)
        var out = ""
        var cursor = first
        for change in changes {
            out += ns.substring(with: NSRange(location: cursor, length: change.range.location - cursor)) + change.number
            cursor = NSMaxRange(change.range)
        }
        return Edit(
            range: NSRange(location: first, length: last - first), replacement: out,
            selection: NSRange(location: shifted(caret, by: changes), length: 0))
    }

    /// `edit`, followed by the renumbering it calls for, as ONE edit (one undo step). The list
    /// renumbered is the one around the edit's caret, or around `location` (in the text after
    /// the edit) when the caret's own line is no longer part of a list.
    static func renumbered(_ edit: Edit, in text: String, around location: Int? = nil) -> Edit {
        let after = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        let caret = edit.selection.location
        guard let fix = renumberList(in: after, around: location ?? caret, keeping: caret) else { return edit }
        let fixed = (after as NSString).replacingCharacters(in: fix.range, with: fix.replacement) as NSString
        // The two edits as one replacement over the span either touched, in the original's terms.
        let delta = (edit.replacement as NSString).length - edit.range.length
        let start = min(edit.range.location, fix.range.location)
        let endAfter = max(edit.range.location + (edit.replacement as NSString).length, NSMaxRange(fix.range))
        let fixDelta = (fix.replacement as NSString).length - fix.range.length
        return Edit(
            range: NSRange(location: start, length: endAfter - delta - start),
            replacement: fixed.substring(with: NSRange(location: start, length: endAfter + fixDelta - start)),
            selection: NSRange(location: fix.selection.location, length: edit.selection.length))
    }

    // MARK: - Pieces

    /// One number to rewrite: the digits' range and what they become.
    struct NumberChange {
        let range: NSRange
        let number: String
    }

    /// One list item line in a block: where its number is and which sibling group it is in.
    private struct Item {
        let line: NSRange
        let indent: String
        let own: Int
        let group: Int
        let votes: Bool
    }

    /// A group of siblings: their depth, whether they are numbered, nested or not.
    private struct Group {
        let depth: Int
        let numbered: Bool
        let nested: Bool
    }

    /// The numbers in `block` that are not what their place in the list says, in order. A
    /// top-level group counts from its lowest number (so moving its first item keeps the start),
    /// a nested one from 1. The line starting at `edited` does not vote on the all-same style:
    /// it is the one just changed.
    static func numberChanges(in ns: NSString, block: NSRange, edited: Int) -> [NumberChange] {
        let (items, groups) = listItems(in: ns, block: block, edited: edited)
        var changes: [NumberChange] = []
        for (g, group) in groups.enumerated() where group.numbered {
            let members = items.filter { $0.group == g }
            let start = group.nested ? 1 : members.map(\.own).min() ?? 1
            let voters = members.filter(\.votes).map(\.own)
            let same = voters.count >= 2 && voters[0] == voters[1]
            for (k, item) in members.enumerated() {
                let want = same ? voters[0] : start + k
                if want != item.own { changes.append(change(item.line, item.indent, item.own, want)) }
            }
        }
        return changes.sorted { $0.range.location < $1.range.location }
    }

    /// Every item line in `block` with its sibling group; a bullet between numbered siblings
    /// starts a new group, as does a deeper item.
    private static func listItems(in ns: NSString, block: NSRange, edited: Int) -> ([Item], [Group]) {
        var groups: [Group] = []
        var items: [Item] = []
        var open: [Int] = []  // indexes into `groups`, outermost first
        var at = block.location
        while at < NSMaxRange(block) {
            var line = ns.lineRange(for: NSRange(location: at, length: 0))
            at = NSMaxRange(line)
            let body = ns.substring(with: line).trimmingCharacters(in: .newlines)
            line.length = (body as NSString).length
            guard let parts = listParts(body) else { continue }
            let depth = depthOf(parts.indent)
            while let top = open.last, groups[top].depth > depth { open.removeLast() }
            let numbered = parts.kind == .number
            if let top = open.last, groups[top].depth == depth, groups[top].numbered != numbered { open.removeLast() }
            if open.last.map({ groups[$0].depth != depth }) ?? true {
                groups.append(Group(depth: depth, numbered: numbered, nested: !open.isEmpty))
                open.append(groups.count - 1)
            }
            let own = Int(parts.marker.trimmingCharacters(in: CharacterSet(charactersIn: ". "))) ?? 1
            items.append(Item(line: line, indent: parts.indent, own: own, group: open[open.count - 1], votes: line.location != edited))
        }
        return (items, groups)
    }

    /// The change for one line's number.
    private static func change(_ line: NSRange, _ indent: String, _ own: Int, _ want: Int) -> NumberChange {
        let digits = NSRange(location: line.location + (indent as NSString).length, length: String(own).utf16.count)
        return NumberChange(range: digits, number: String(want))
    }

    /// `location` moved by the changes before it.
    private static func shifted(_ location: Int, by changes: [NumberChange]) -> Int {
        changes.reduce(location) { at, c in
            NSMaxRange(c.range) <= location ? at + c.number.utf16.count - c.range.length : at
        }
    }

    /// The whole lines of the list around `location`: up and down from its line through item
    /// lines, indented lines and blank lines inside the list; at most 2,000 lines each way.
    static func listBlock(in ns: NSString, around location: Int) -> NSRange? {
        func kind(_ r: NSRange) -> LineKind {
            let s = ns.substring(with: r).trimmingCharacters(in: .newlines)
            if s.trimmingCharacters(in: .whitespaces).isEmpty { return .blank }
            if listParts(s) != nil { return .item }
            return s.first == " " || s.first == "\t" ? .indented : .plain
        }
        let here = ns.lineRange(for: NSRange(location: min(location, ns.length), length: 0))
        guard kind(here) == .item || kind(here) == .indented else { return nil }
        var start = here.location, end = NSMaxRange(here)
        var steps = 0
        var pending = start  // the top of a blank run, taken only if list lines lie above it
        while pending > 0, steps < 2000 {
            let previous = ns.lineRange(for: NSRange(location: pending - 1, length: 0))
            steps += 1
            switch kind(previous) {
            case .plain: pending = 0
            case .blank: pending = previous.location
            case .item, .indented:
                pending = previous.location
                start = previous.location
            }
        }
        steps = 0
        var probe = end
        while probe < ns.length, steps < 2000 {
            let next = ns.lineRange(for: NSRange(location: probe, length: 0))
            steps += 1
            switch kind(next) {
            case .plain: probe = ns.length
            case .blank: probe = NSMaxRange(next)
            case .item, .indented:
                probe = NSMaxRange(next)
                end = NSMaxRange(next)
            }
        }
        return NSRange(location: start, length: end - start)
    }

    /// What a line is to a list.
    private enum LineKind { case item, indented, blank, plain }
}
