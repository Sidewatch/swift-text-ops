//
//  IndentGuidesTests.swift
//  TextOpsTests
//
//  The guides each line shows: its own indent's, or for a blank line the surrounding text's.
//
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// `IndentGuides`.
final class IndentGuidesTests: XCTestCase {
    /// The guides on every line of `text`, each asked on its own.
    private func levels(_ text: String, width: Int = 4) -> [Int] {
        let string = text as NSString
        let index = LineStartIndex(scanning: string)
        return (1...index.count).map { IndentGuides.run(around: $0, in: string, index: index, width: width).levels }
    }

    private func columns(_ line: String, width: Int = 4) -> Int? {
        let string = line as NSString
        return IndentGuides.columns(ofLine: 1, in: string, index: LineStartIndex(scanning: string), width: width)
    }

    func testALineIsReadFromItsLeadingSpacesAndTabs() {
        XCTAssertEqual(columns("text"), 0)
        XCTAssertEqual(columns("      six"), 6)
        XCTAssertEqual(columns("\t\ttabs"), 8)
        XCTAssertEqual(columns("  \tmixed"), 4, "a tab runs to the next stop, not four more")
        XCTAssertEqual(columns("\t two", width: 2), 3)
        XCTAssertEqual(columns("    x    y"), 4, "only the leading run")
    }

    func testALineOfNothingButWhitespaceIsBlank() {
        XCTAssertNil(columns(""))
        XCTAssertNil(columns("\n"))
        XCTAssertNil(columns("    \n"), "spaces and a break")
        XCTAssertNil(columns("\t\t"), "tabs to the end of the text")
        XCTAssertNil(columns("  \r\n"), "a CRLF break")
        XCTAssertNil(columns(" \u{2028}"), "a Unicode line separator")
        XCTAssertNil(IndentGuides.columns(ofLine: 0, in: "x", index: LineStartIndex(scanning: "x"), width: 4))
        XCTAssertNil(IndentGuides.columns(ofLine: 2, in: "x", index: LineStartIndex(scanning: "x"), width: 4), "past the last line")
    }

    func testALineAllWhitespaceAsFarAsItIsReadCountsAsText() {
        let wide = String(repeating: " ", count: IndentGuides.scanLimit + 40)
        XCTAssertEqual(columns(wide + "x"), IndentGuides.scanLimit)
        XCTAssertEqual(columns(wide), IndentGuides.scanLimit, "not called blank on the strength of a part")
        XCTAssertNil(columns(String(repeating: " ", count: IndentGuides.scanLimit)), "read whole, it is blank")
    }

    func testOneGuideForEachIndentLevelBegun() {
        XCTAssertEqual([0, 1, 3, 4, 5, 8, 9].map { IndentGuides.levels(columns: $0, width: 4) }, [0, 1, 1, 1, 2, 2, 3])
        XCTAssertEqual(IndentGuides.levels(columns: 3, width: 0), 3, "a width of nothing is one column")
    }

    func testABlankLineInsideABlockCarriesTheBlocksGuides() {
        let text = """
            class Shape {
                function area() {
                    $width = 2;

                    if ( $width > 1 ) {
                        return $width;
                    }

                    return 0;
                }

                function name() {

                    return 'shape';

                }
            }
            """
        XCTAssertEqual(
            levels(text),
            [
                0,  // class Shape {
                1,  //     function area() {
                2,  //         $width = 2;
                2,  // blank, between two lines of the body
                2,  //         if ( … ) {
                3,  //             return $width;
                2,  //         }
                2,  // blank, between two lines of the body
                2,  //         return 0;
                1,  //     }
                1,  // blank, between two methods
                1,  //     function name() {
                2,  // blank, under the line that opens the body
                2,  //         return 'shape';
                2,  // blank, above the line that closes the body
                1,  //     }
                0,  // }
            ])
    }

    func testABlankLineTakesOneMoreThanTheShallowerLinesWholeLevels() {
        XCTAssertEqual(IndentGuides.levels(blankBetween: 4, and: 4, width: 4), 1)
        XCTAssertEqual(IndentGuides.levels(blankBetween: 4, and: 8, width: 4), 2, "under an opener")
        XCTAssertEqual(IndentGuides.levels(blankBetween: 8, and: 4, width: 4), 2, "above a closer")
        XCTAssertEqual(IndentGuides.levels(blankBetween: 0, and: 12, width: 4), 1, "a jump of three levels opens one")
        XCTAssertEqual(IndentGuides.levels(blankBetween: 9, and: 9, width: 4), 3, "alike, part-way into a level")
        XCTAssertEqual(IndentGuides.levels(blankBetween: 6, and: 9, width: 4), 2)
        XCTAssertEqual(IndentGuides.levels(blankBetween: 0, and: 0, width: 4), 0)
    }

    func testBlankLinesAtTheTopAndBottomShowNone() {
        XCTAssertEqual(levels("\n\n    a\n\n    b\n\n"), [0, 0, 1, 1, 1, 0])
        XCTAssertEqual(IndentGuides.levels(blankBetween: nil, and: 8, width: 4), 0)
        XCTAssertEqual(IndentGuides.levels(blankBetween: 8, and: nil, width: 4), 0)
        XCTAssertEqual(levels(""), [0])
        XCTAssertEqual(levels("   "), [0])
    }

    func testEveryLineOfABlankRunGetsTheRunsAnswerAndItsExtent() {
        let text = "    a\n\n  \n\t\n    b\nc" as NSString
        let index = LineStartIndex(scanning: text)
        for line in 2...4 {
            XCTAssertEqual(
                IndentGuides.run(around: line, in: text, index: index, width: 4), IndentGuideRun(lines: 2...4, levels: 1),
                "asked at line \(line)")
        }
        XCTAssertEqual(IndentGuides.run(around: 1, in: text, index: index, width: 4), IndentGuideRun(lines: 1...1, levels: 1))
        XCTAssertEqual(IndentGuides.run(around: 6, in: text, index: index, width: 4), IndentGuideRun(lines: 6...6, levels: 0))
        XCTAssertEqual(
            IndentGuides.run(around: 9, in: text, index: index, width: 4), IndentGuideRun(lines: 9...9, levels: 0), "past the end")
    }

    /// The lines an edit of `lines` redraws, in a text of the given lines.
    private func redrawn(_ lines: ClosedRange<Int>, in text: [String]) -> ClosedRange<Int> {
        let string = text.joined(separator: "\n") as NSString
        return IndentGuides.linesToRedraw(afterEditing: lines, in: string, index: LineStartIndex(scanning: string), width: 4)
    }

    func testAnEditRedrawsTheBlankRunsThatTouchIt() {
        let text = ["a", "", "  ", "    b", "", "c", "d", "", "", "e"]
        XCTAssertEqual(redrawn(4...4, in: text), 2...5, "the blank lines above and the one below take their guides from line 4")
        XCTAssertEqual(redrawn(6...6, in: text), 5...6, "a blank line above, text below")
        XCTAssertEqual(redrawn(7...7, in: text), 7...9, "text above, two blank lines below")
        XCTAssertEqual(redrawn(6...7, in: text), 5...9, "an edit of two lines reaches both ways")
        XCTAssertEqual(redrawn(1...1, in: text), 1...3, "the first line has nothing above")
    }

    func testAnEditBetweenLinesOfTextRedrawsOnlyItself() {
        let text = ["a", "    b", "c", "", "d"]
        XCTAssertEqual(redrawn(2...2, in: text), 2...2, "the blank line two below reads line 3 and line 5, not line 2")
        XCTAssertEqual(redrawn(1...1, in: text), 1...1)
    }

    func testAnEditedBlankLineRedrawsItsWholeRun() {
        // A line emptied between two blank runs joins them, and the join shows what its ends carry.
        let text = ["    a", "", "", "", "", "    b"]
        XCTAssertEqual(redrawn(3...3, in: text), 2...5)
        XCTAssertEqual(redrawn(2...2, in: text), 2...5, "its own line is the run's first")
        XCTAssertEqual(redrawn(5...5, in: text), 2...5)
    }

    func testAnEditPastTheEndIsHeldToTheText() {
        XCTAssertEqual(redrawn(7...9, in: ["a", "", "b"]), 2...3, "the last line, and the blank line above it")
        XCTAssertEqual(redrawn(1...1, in: ["a", "", "", ""]), 1...3, "the empty line after the final break is no line of the index")
        XCTAssertEqual(redrawn(0...0, in: ["", "a"]), 1...1)
        XCTAssertEqual(redrawn(1...1, in: [""]), 1...1)
    }

    func testEveryKindOfLineBreakReadsAlike() {
        let lines = ["{", "    a", "", "    b", "}"]
        for separator in ["\n", "\r\n", "\r", "\u{2028}", "\u{85}"] {
            XCTAssertEqual(
                levels(lines.joined(separator: separator)), [0, 1, 1, 1, 0], "joined by \(separator.unicodeScalars.map(\.value))")
        }
    }

    func testTheWidthDecidesTheLevels() {
        let text = "a\n  b\n\n    c\n\n  d"
        XCTAssertEqual(levels(text, width: 2), [0, 1, 2, 2, 2, 1])
        XCTAssertEqual(levels(text, width: 4), [0, 1, 1, 1, 1, 1])
        XCTAssertEqual(levels(text, width: 8), [0, 1, 1, 1, 1, 1])
    }

    func testARunPastTheLimitShowsNoneWhicheverLineIsAsked() {
        let limit = IndentGuides.blankRunLimit
        for (count, expected) in [(limit, 1), (limit + 1, 0), (2 * limit + 7, 0)] {
            let text = ("    a\n" + String(repeating: "\n", count: count) + "    b") as NSString
            let index = LineStartIndex(scanning: text)
            let answers = Set((2...(count + 1)).map { IndentGuides.run(around: $0, in: text, index: index, width: 4).levels })
            XCTAssertEqual(answers, [expected], "a run of \(count) blank lines")
        }
    }

    func testAnOverlongRunComesBackAsThePartThatWasRead() {
        let limit = IndentGuides.blankRunLimit
        let text = ("    a\n" + String(repeating: "\n", count: 3 * limit) + "    b") as NSString
        let index = LineStartIndex(scanning: text)
        let middle = 2 + limit + limit / 2
        let run = IndentGuides.run(around: middle, in: text, index: index, width: 4)
        XCTAssertEqual(run, IndentGuideRun(lines: (middle - limit)...(middle + limit), levels: 0))
    }
}
