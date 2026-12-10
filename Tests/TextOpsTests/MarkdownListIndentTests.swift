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
            MarkdownFormatting.listIndent(in: ordered, selection: caret(10)).map { apply($0, to: ordered) }, "1. one\n   1. ",
            "under `1. ` the step is three, and a nested list starts at 1")
        let wide = "10. ten\n11. "
        XCTAssertEqual(MarkdownFormatting.listIndent(in: wide, selection: caret(12)).map { apply($0, to: wide) }, "10. ten\n    1. ")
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

final class MarkdownListEditingTests: XCTestCase {

    private func apply(_ e: MarkdownFormatting.Edit?, to text: String) -> String? {
        e.map { (text as NSString).replacingCharacters(in: $0.range, with: $0.replacement) }
    }

    private func caret(_ i: Int) -> NSRange { NSRange(location: i, length: 0) }

    func testNestingAndUnnestingRenumberBothLists() {
        let text = "1. a\n2. b\n3. c"
        let nest = MarkdownFormatting.listIndent(in: text, selection: caret(8))
        XCTAssertEqual(apply(nest, to: text), "1. a\n   1. b\n2. c", "b starts the nested list, c moves up to 2")
        XCTAssertEqual(nest?.selection, caret(11), "the caret stays after b's marker")
        let nested = "1. a\n   1. b\n2. c"
        XCTAssertEqual(apply(MarkdownFormatting.listOutdent(in: nested, selection: caret(11)), to: nested), "1. a\n2. b\n3. c")
    }

    func testReturnInTheMiddleRenumbersTheRest() {
        let text = "1. a\n2. b"
        let e = MarkdownFormatting.listContinuation(in: text, caret: 4)
        XCTAssertEqual(apply(e, to: text), "1. a\n2. \n3. b")
        XCTAssertEqual(e?.selection, caret(8))
        let ones = "1. a\n1. b"
        XCTAssertEqual(
            apply(MarkdownFormatting.listContinuation(in: ones, caret: 9), to: ones), "1. a\n1. b\n1. ",
            "an all-1 list stays all 1")
    }

    func testReturnOnAnEmptyNestedItemMovesItOutFirst() {
        let text = "- a\n  - "
        let e = MarkdownFormatting.listContinuation(in: text, caret: 8)
        XCTAssertEqual(apply(e, to: text), "- a\n- ")
        XCTAssertEqual(e?.selection, caret(6))
        XCTAssertEqual(
            apply(MarkdownFormatting.listContinuation(in: "- a\n- ", caret: 6), to: "- a\n- "), "- a\n", "top level: the list ends")
    }

    func testBackspaceAfterTheMarker() {
        XCTAssertEqual(
            apply(MarkdownFormatting.listBackspace(in: "- [ ] x", selection: caret(6)), to: "- [ ] x"), "- x", "a task loses its box")
        XCTAssertEqual(apply(MarkdownFormatting.listBackspace(in: "- a\n  - b", selection: caret(8)), to: "- a\n  - b"), "- a\n- b")
        let top = MarkdownFormatting.listBackspace(in: "1. a\n2. b\n3. c", selection: caret(8))
        XCTAssertEqual(
            apply(top, to: "1. a\n2. b\n3. c"), "1. a\nb\n3. c", "the marker goes; Markdown reads the text as part of the item above")
        XCTAssertEqual(top?.selection, caret(5))
        XCTAssertNil(MarkdownFormatting.listBackspace(in: "- ab", selection: caret(3)), "inside the text: an ordinary Backspace")
        XCTAssertNil(MarkdownFormatting.listBackspace(in: "- ab", selection: NSRange(location: 2, length: 1)))
    }

    func testBackspaceOnAnEmptyItemLeavesTheListFromAnyDepth() {
        let deep = "- a\n  - b\n    - c\n      - "
        let e = MarkdownFormatting.listBackspace(in: deep, selection: caret((deep as NSString).length))
        XCTAssertEqual(apply(e, to: deep), "- a\n  - b\n    - c\n", "marker and indent go in one press")
        XCTAssertEqual(e?.selection, caret((deep as NSString).length - 8), "the caret at the start of the now plain line")

        let padded = "- a\n  -   \nz"
        XCTAssertEqual(
            apply(MarkdownFormatting.listBackspace(in: padded, selection: caret(8)), to: padded), "- a\n\nz",
            "spaces after the marker are not text, and go with it; the line break stays")

        let withText = "- a\n  - b\n    - c"
        XCTAssertEqual(
            apply(MarkdownFormatting.listBackspace(in: withText, selection: caret(16)), to: withText), "- a\n  - b\n  - c",
            "an item with text still moves out one level at a time")

        let task = "- a\n  - [ ] "
        let unboxed = apply(MarkdownFormatting.listBackspace(in: task, selection: caret(12)), to: task) ?? ""
        XCTAssertEqual(unboxed, "- a\n  - ", "an empty task loses its box first")
        XCTAssertEqual(apply(MarkdownFormatting.listBackspace(in: unboxed, selection: caret(8)), to: unboxed), "- a\n", "then the rest")
    }

    func testBackspaceOnAnEmptyNumberedItemRenumbersTheOnesAfter() {
        let text = "1. a\n   1. b\n   2. \n   3. c"
        let e = MarkdownFormatting.listBackspace(in: text, selection: caret(19))
        XCTAssertEqual(apply(e, to: text), "1. a\n   1. b\n\n   2. c")
        XCTAssertEqual(e?.selection, caret(13))
    }

    func testShiftReturnBreaksInsideTheItem() {
        let e = MarkdownFormatting.listLineBreak(in: "  1. ab", selection: caret(6))
        XCTAssertEqual(apply(e, to: "  1. ab"), "  1. a\n     b", "lined up under the text")
        XCTAssertEqual(e?.selection, caret(12))
        XCTAssertEqual(apply(MarkdownFormatting.listLineBreak(in: "- [ ] x", selection: caret(7)), to: "- [ ] x"), "- [ ] x\n  ")
        XCTAssertNil(MarkdownFormatting.listLineBreak(in: "plain", selection: caret(2)))
    }

    func testRenumberingReadsTheWholeListAndOnlyIt() {
        let text = "Intro\n\n1. a\n\n3. b\n   more\n7. c\n\nAfter\n1. x\n5. y"
        let e = MarkdownFormatting.renumberList(in: text, around: 13)
        XCTAssertEqual(
            apply(e, to: text), "Intro\n\n1. a\n\n2. b\n   more\n3. c\n\nAfter\n1. x\n5. y",
            "blank and indented lines stay inside; a plain line ends the list")
        XCTAssertNil(MarkdownFormatting.renumberList(in: "1. a\n2. b", around: 0))
        let loose = "1. a\n\n5. b"
        XCTAssertEqual(
            apply(MarkdownFormatting.renumberList(in: loose, around: 0), to: loose), "1. a\n\n2. b", "a blank line below stays inside too")
        XCTAssertEqual(
            apply(MarkdownFormatting.renumberList(in: "4. a\n9. b", around: 0), to: "4. a\n9. b"), "4. a\n5. b", "counts from the first")
        let mixed = "1. a\n- b\n5. c"
        XCTAssertEqual(apply(MarkdownFormatting.renumberList(in: mixed, around: 0), to: mixed), nil, "a bullet starts a new group")
        let deep = "1. a\n   4. b\n   9. c\n2. d"
        XCTAssertEqual(apply(MarkdownFormatting.renumberList(in: deep, around: 0), to: deep), "1. a\n   1. b\n   2. c\n2. d")
        let wide = "9. a\n9. b\n3. c"
        let w = MarkdownFormatting.renumberList(in: wide, around: 14)
        XCTAssertEqual(apply(w, to: wide), "9. a\n9. b\n9. c")
        let swapped = "2. a\n1. b"
        XCTAssertEqual(
            apply(MarkdownFormatting.renumberList(in: swapped, around: 5), to: swapped), "1. a\n2. b",
            "a moved first item: the list still starts at its lowest number")
        let shrink = "10. a\n11. b\n5. c"
        let g = MarkdownFormatting.renumberList(in: shrink, around: 16)
        XCTAssertEqual(apply(g, to: shrink), "5. a\n6. b\n7. c")
        XCTAssertEqual(g?.selection, caret(14), "a caret after numbers that shrank moves back with them")
    }
}
