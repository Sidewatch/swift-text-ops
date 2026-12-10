//
//  WrapIndentTests.swift
//  TextOpsTests
//
//  The column a wrapped line's continuation rows start at.
//
//  Created by David Sherlock on 12/10/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

final class WrapIndentTests: XCTestCase {
    private func column(_ line: String, tab: Int = 4, markdown: Bool = false) -> Int {
        WrapIndent.column(ofLineAt: 0, in: line as NSString, tabWidth: tab, markdownLists: markdown)
    }

    func testALinesOwnIndentationIsTheColumn() {
        XCTAssertEqual(column("let a = 1"), 0, "a line at the margin wraps to the margin")
        XCTAssertEqual(column("        return x"), 8)
        XCTAssertEqual(column("    "), 4, "a line of spaces alone")
        XCTAssertEqual(column(""), 0)
    }

    func testATabRunsToTheNextTabStop() {
        XCTAssertEqual(column("\tx"), 4)
        XCTAssertEqual(column("\t\tx", tab: 2), 4)
        XCTAssertEqual(column("  \tx"), 4, "two spaces, then a tab to the same stop")
        XCTAssertEqual(column("     \tx"), 8, "five spaces are past the first stop")
        XCTAssertEqual(column("\tx", tab: 0), 1, "a tab width of zero is read as one")
    }

    func testAMarkdownListItemContinuesUnderItsText() {
        XCTAssertEqual(column("- item", markdown: true), 2)
        XCTAssertEqual(column("    * item", markdown: true), 6)
        XCTAssertEqual(column("  + item", markdown: true), 4)
        XCTAssertEqual(column("1. item", markdown: true), 3)
        XCTAssertEqual(column("  10. item", markdown: true), 6)
        XCTAssertEqual(column("- [ ] task", markdown: true), 2, "under the box, where Shift-Return continues a task")
        XCTAssertEqual(column("    - item"), 4, "outside Markdown a dash is text")
    }

    func testOnlyARealMarkerCounts() {
        XCTAssertEqual(column("  -item", markdown: true), 2, "no space after the dash")
        XCTAssertEqual(column("  1.5 is a number", markdown: true), 2)
        XCTAssertEqual(column("  12", markdown: true), 2, "digits and nothing after")
        XCTAssertEqual(column("  -", markdown: true), 2)
        XCTAssertEqual(column("  --- ", markdown: true), 2)
        XCTAssertEqual(column("  text - dash", markdown: true), 2, "a dash further along is not a marker")
    }

    func testItAgreesWithTheListKeysAboutWhatAnItemIs() {
        for line in ["- a", "  * a", "+ a", "1. a", "   23. a", "- [ ] a", "  - [x] a", "-a", "1.a", "a - b", "    plain", "1) a", ""] {
            let expected: Int
            if let parts = MarkdownFormatting.listParts(line) {
                let marker = parts.kind == .task ? String(parts.marker.prefix(2)) : parts.marker
                expected = MarkdownFormatting.depthOf(parts.indent) + (marker as NSString).length
            } else {
                expected = MarkdownFormatting.depthOf(String(line.prefix { $0 == " " || $0 == "\t" }))
            }
            XCTAssertEqual(column(line, markdown: true), expected, line.debugDescription)
        }
    }

    func testTheLineIsReadFromItsStartAndNoFurtherThanTheLimit() {
        let text = "first\n    - second line" as NSString
        XCTAssertEqual(WrapIndent.column(ofLineAt: 6, in: text, tabWidth: 4, markdownLists: true), 6)
        XCTAssertEqual(WrapIndent.column(ofLineAt: 99, in: text, tabWidth: 4), 0, "past the end")
        XCTAssertEqual(WrapIndent.column(ofLineAt: -1, in: text, tabWidth: 4), 0)
        let deep = String(repeating: " ", count: WrapIndent.scanLimit + 50) + "- x"
        XCTAssertEqual(column(deep, markdown: true), WrapIndent.scanLimit, "a bounded read, whatever the line holds")
    }
}
