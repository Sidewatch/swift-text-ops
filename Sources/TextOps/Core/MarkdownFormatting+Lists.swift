//
//  MarkdownFormatting+Lists.swift
//  TextOps
//
//  Tab and Shift-Tab on a Markdown list item: the whole item moves, by its parent's marker width.
//
//  Created by David Sherlock on 12/10/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

extension MarkdownFormatting {

    /// Tab on a list item (bullet, numbered or task) nests the whole item: its line is indented
    /// and the caret moves with the text. It applies when the caret is in the marker or right
    /// after it (an empty item included), or when a selection lies inside the item's one line;
    /// a caret inside the item's text is an ordinary Tab, as in VS Code's Markdown All in One.
    /// A multi-line selection is the editor's block indent, not this.
    ///
    /// The step is the marker width of the nearest list item above at the same depth or
    /// shallower (`- ` is 2, `1. ` is 3, `10. ` is 4), which is what CommonMark needs to read
    /// the item as nested; with no item above, `fallback`. A line indented with tabs gets a tab.
    public static func listIndent(in text: String, selection: NSRange, fallback: Int = 4) -> Edit? {
        let ns = text as NSString
        guard let item = listItem(in: ns, selection: selection) else { return nil }
        let markerEnd = item.line.location + ((item.parts.indent + item.parts.marker) as NSString).length
        guard selection.length > 0 || selection.location <= markerEnd else { return nil }
        let step = nestingWidth(above: item.line, depth: depthOf(item.parts.indent), in: ns) ?? fallback
        let pad = item.parts.indent.contains("\t") ? "\t" : String(repeating: " ", count: step)
        let padLength = (pad as NSString).length
        return Edit(
            range: NSRange(location: item.line.location, length: 0), replacement: pad,
            selection: NSRange(location: selection.location + padLength, length: selection.length))
    }

    /// Shift-Tab on a list item, the caret anywhere on its line: the item moves out one level, by
    /// the same step `listIndent` uses (so a list nested by two spaces comes out two, not four).
    /// Nil for an item that is not indented, or a selection over several lines.
    public static func listOutdent(in text: String, selection: NSRange, fallback: Int = 4) -> Edit? {
        let ns = text as NSString
        guard let item = listItem(in: ns, selection: selection), !item.parts.indent.isEmpty else { return nil }
        let leading = item.parts.indent as NSString
        let remove: Int
        if leading.hasPrefix("\t") {
            remove = 1
        } else {
            let step = nestingWidth(above: item.line, depth: depthOf(item.parts.indent) - 1, in: ns) ?? fallback
            var spaces = 0
            while spaces < leading.length, spaces < step, leading.character(at: spaces) == 0x20 { spaces += 1 }
            remove = spaces
        }
        guard remove > 0 else { return nil }
        let start = item.line.location
        let caret = max(start, selection.location - remove)
        return Edit(
            range: NSRange(location: start, length: remove), replacement: "",
            selection: NSRange(location: caret, length: selection.length))
    }

    // MARK: - Pieces

    /// The list item whose line holds the whole selection, with that line's range (its break
    /// excluded) and parts; nil for a plain line, a quote or a selection over several lines.
    static func listItem(in ns: NSString, selection: NSRange) -> (line: NSRange, parts: Parts)? {
        guard selection.location >= 0, NSMaxRange(selection) <= ns.length else { return nil }
        var line = ns.lineRange(for: NSRange(location: selection.location, length: 0))
        let body = ns.substring(with: line)
        let trimmed = body.trimmingCharacters(in: .newlines)
        line.length = (trimmed as NSString).length
        guard NSMaxRange(selection) <= NSMaxRange(line), let parts = listParts(trimmed) else { return nil }
        return (line, parts)
    }

    /// The width of an indent in columns, a tab counting four.
    static func depthOf(_ indent: String) -> Int {
        indent.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
    }

    /// The marker width (marker and its spaces; a task's box not counted) of the nearest list
    /// item above `line` whose indent is at most `depth` columns. Looks back at most 500 lines.
    static func nestingWidth(above line: NSRange, depth: Int, in ns: NSString) -> Int? {
        guard depth >= 0 else { return nil }
        var end = line.location
        var looked = 0
        while end > 0, looked < 500 {
            let previous = ns.lineRange(for: NSRange(location: end - 1, length: 0))
            end = previous.location
            looked += 1
            let text = ns.substring(with: previous).trimmingCharacters(in: .newlines)
            guard let parts = listParts(text), depthOf(parts.indent) <= depth else { continue }
            let marker = parts.kind == .task ? String(parts.marker.prefix(2)) : parts.marker
            return (marker as NSString).length
        }
        return nil
    }
}
