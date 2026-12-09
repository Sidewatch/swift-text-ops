//
//  MarkdownListIndentTests.swift
//  TextOpsTests
//
//  Tab and Shift-Tab on a Markdown list item.
//

import XCTest
@testable import TextOps

final class MarkdownListIndentTests: XCTestCase {

    private func apply(_ e: MarkdownFormatting.Edit, to text: String) -> String {
        (text as NSString).replacingCharacters(in: e.range, with: e.replacement)
    }

    private func caret(_ i: Int) -> NSRange { NSRange(location: i, length: 0) }

    func testTabNestsAnEmptyItemByItsParentsMarkerWidth() {
        let text = "- one\n- "
        let e = MarkdownFormatting.listIndent(in: text, selection: caret(8))
        XCTAssertEqual(e.map { apply($0, to: text) }, "- one\n  - ")
        XCTAssertEqual(e?.selection, caret(10), "the caret moves with the marker")
        let ordered = "1. one\n2. "
        XCTAssertEqual(
            MarkdownFormatting.listIndent(in: ordered, selection: caret(10)).map { apply($0, to: ordered) }, "1. one\n   2. ",
            "under `1. ` the step is three")
        let wide = "10. ten\n11. "
        XCTAssertEqual(MarkdownFormatting.listIndent(in: wide, selection: caret(12)).map { apply($0, to: wide) }, "10. ten\n    11. ")
    }

    func testTabNestsUnderTheNearestShallowerItemNotTheFirst() {
        let text = "1. a\n   - b\n   - "
        let e = MarkdownFormatting.listIndent(in: text, selection: caret((text as NSString).length))
        XCTAssertEqual(e.map { apply($0, to: text) }, "1. a\n   - b\n     - ", "the sibling `- ` at the same depth sets the step")
        let past = "- a\n  1. x\n- "
        XCTAssertEqual(
            MarkdownFormatting.listIndent(in: past, selection: caret(13)).map { apply($0, to: past) }, "- a\n  1. x\n  - ",
            "a deeper item above is skipped")
        let task = "- [ ] a\n- [ ] "
        XCTAssertEqual(
            MarkdownFormatting.listIndent(in: task, selection: caret(14)).map { apply($0, to: task) }, "- [ ] a\n  - [ ] ",
            "a task's box is not part of the width")
    }

    func testTabWorksInTheMarkerButNotInTheText() {
        let text = "- one\n- two"
        XCTAssertNotNil(MarkdownFormatting.listIndent(in: text, selection: caret(8)), "right after the marker")
        XCTAssertNotNil(MarkdownFormatting.listIndent(in: text, selection: caret(6)), "at the line's start")
        XCTAssertNil(MarkdownFormatting.listIndent(in: text, selection: caret(10)), "inside the text: an ordinary Tab")
        let word = MarkdownFormatting.listIndent(in: text, selection: NSRange(location: 8, length: 3))
        XCTAssertEqual(word.map { apply($0, to: text) }, "- one\n  - two", "a selection in the item nests it")
        XCTAssertEqual(word?.selection, NSRange(location: 10, length: 3), "and keeps the same text selected")
        XCTAssertNil(
            MarkdownFormatting.listIndent(in: text, selection: NSRange(location: 2, length: 7)), "two lines: the block indent's job")
        XCTAssertNil(MarkdownFormatting.listIndent(in: "plain", selection: caret(0)))
        XCTAssertNil(MarkdownFormatting.listIndent(in: "> quote", selection: caret(2)))
    }

    func testTabWithNoItemAboveUsesTheFallbackAndTabsStayTabs() {
        XCTAssertEqual(MarkdownFormatting.listIndent(in: "- ", selection: caret(2), fallback: 4).map { apply($0, to: "- ") }, "    - ")
        let tabbed = "- a\n\t- b\n\t- "
        XCTAssertEqual(MarkdownFormatting.listIndent(in: tabbed, selection: caret(12)).map { apply($0, to: tabbed) }, "- a\n\t- b\n\t\t- ")
    }

    func testShiftTabOutdentsByTheParentsStepFromAnywhereOnTheLine() {
        let text = "1. a\n   2. b"
        let e = MarkdownFormatting.listOutdent(in: text, selection: caret(12))
        XCTAssertEqual(e.map { apply($0, to: text) }, "1. a\n2. b")
        XCTAssertEqual(e?.selection, caret(9))
        let two = "- a\n  - b\n    - c"
        XCTAssertEqual(
            MarkdownFormatting.listOutdent(in: two, selection: caret(17)).map { apply($0, to: two) }, "- a\n  - b\n  - c",
            "out by two, to the sibling's depth")
        let mixed = "1. a\n   - b\n     - c"
        XCTAssertEqual(
            MarkdownFormatting.listOutdent(in: mixed, selection: caret(20)).map { apply($0, to: mixed) }, "1. a\n   - b\n   - c",
            "the step is the parent's `- `, not the list's `1. `")
        let start = MarkdownFormatting.listOutdent(in: "- a\n  - b", selection: caret(4))
        XCTAssertEqual(start?.selection, caret(4), "a caret in the indent stays on the line")
        XCTAssertNil(MarkdownFormatting.listOutdent(in: "- a", selection: caret(3)), "a top-level item")
        XCTAssertEqual(
            MarkdownFormatting.listOutdent(in: "- a\n\t\t- b", selection: caret(9)).map { apply($0, to: "- a\n\t\t- b") }, "- a\n\t- b")
    }
}
