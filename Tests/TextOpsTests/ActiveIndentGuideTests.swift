//
//  ActiveIndentGuideTests.swift
//  TextOpsTests
//
//  The guide of the block the caret is in.
//
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// `IndentGuides.active(at:in:index:width:limit:)`.
final class ActiveIndentGuideTests: XCTestCase {
    private let code = """
        func a() {
            let x = 1

            if y {
                z()
            }
        }
        done()
        """

    private func active(_ line: Int, in text: String? = nil, limit: Int = 2_000) -> ActiveIndentGuide? {
        let string = (text ?? code) as NSString
        return IndentGuides.active(at: line, in: string, index: LineStartIndex(scanning: string), width: 4, limit: limit)
    }

    func testOnALineThatOpensABlockItIsThatBlocksGuide() {
        XCTAssertEqual(active(1), ActiveIndentGuide(level: 0, lines: 2...6), "the function's body, blank line and all")
        XCTAssertEqual(active(4), ActiveIndentGuide(level: 1, lines: 5...5), "the if's body")
    }

    func testOnALineThatClosesABlockItIsTheBlockAbove() {
        XCTAssertEqual(active(6), ActiveIndentGuide(level: 1, lines: 5...5))
        XCTAssertEqual(active(7), ActiveIndentGuide(level: 0, lines: 2...6))
    }

    func testInsideABlockItIsTheInnermostGuideTheLineShows() {
        XCTAssertEqual(active(2), ActiveIndentGuide(level: 0, lines: 2...6))
        XCTAssertEqual(active(5), ActiveIndentGuide(level: 1, lines: 5...5))
    }

    func testABlankLineTakesTheBlockItsGuidesComeFrom() {
        XCTAssertEqual(active(3), ActiveIndentGuide(level: 0, lines: 2...6))
    }

    func testAtTheTopLevelThereIsNone() {
        XCTAssertNil(active(8))
        XCTAssertNil(active(1, in: "a\nb\nc"))
        XCTAssertNil(active(0)); XCTAssertNil(active(99))
    }

    func testTheBlockIsReadNoFurtherThanTheLimit() {
        let long = "open\n" + String(repeating: "    body\n", count: 20) + "close"
        XCTAssertEqual(active(1, in: long), ActiveIndentGuide(level: 0, lines: 2...21))
        XCTAssertEqual(active(1, in: long, limit: 5), ActiveIndentGuide(level: 0, lines: 2...7))
        XCTAssertEqual(active(10, in: long, limit: 3), ActiveIndentGuide(level: 0, lines: 7...13))
    }

    func testTabsCountByTheirWidth() {
        XCTAssertEqual(active(1, in: "a {\n\tb\n\tc\n}"), ActiveIndentGuide(level: 0, lines: 2...3))
    }
}
