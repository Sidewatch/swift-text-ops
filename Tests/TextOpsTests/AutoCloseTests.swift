//
//  AutoCloseTests.swift
//  TextOpsTests
//
//  Every rule of the auto-closer, pinned.
//
//  Created by David Sherlock on 9/5/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// Every rule of the auto-closer, pinned. The editor that hosts it only applies the action.
final class AutoCloseTests: XCTestCase {
    private func decide(
        _ typed: String, _ text: String, caret: Int, length: Int = 0, quotes: Bool = true,
        pairs: Bool = true, wraps: Bool = true, marks: Set<Character> = []
    ) -> AutoClose.Action {
        AutoClose.decide(
            typed: typed, in: text as NSString, at: NSRange(location: caret, length: length), allowQuotes: quotes,
            pairs: pairs, wraps: wraps, marks: marks)
    }

    func testOpenerPairsOnlyBeforeNothingWhitespaceOrACloser() {
        XCTAssertEqual(decide("(", "", caret: 0), .insertPair(open: "(", close: ")"))
        XCTAssertEqual(decide("(", "x ", caret: 1), .insertPair(open: "(", close: ")"))
        XCTAssertEqual(decide("[", "a)", caret: 1), .insertPair(open: "[", close: "]"), "before a closer")
        XCTAssertEqual(decide("(", "foo", caret: 0), .passThrough, "`(` before `foo` must not become `()foo`")
    }

    func testCloserTypedOntoTheSameCloserStepsOver() {
        XCTAssertEqual(decide(")", "()", caret: 1), .stepOver)
        XCTAssertEqual(decide(")", "(x", caret: 2), .passThrough)
        XCTAssertEqual(decide(")", "()", caret: 0, length: 1), .passThrough, "never over a selection")
    }

    func testQuotesNeverPairNextToAWordAndCanBeDisabled() {
        XCTAssertEqual(decide("'", "don", caret: 3), .passThrough, "don't")
        XCTAssertEqual(decide("\"", "foo|bar".replacingOccurrences(of: "|", with: ""), caret: 3), .passThrough, "\"foo|bar")
        XCTAssertEqual(decide("\"", "x = ", caret: 4), .insertPair(open: "\"", close: "\""))
        XCTAssertEqual(decide("\"", "\"\"", caret: 1), .stepOver)
        XCTAssertEqual(decide("\"", "x = ", caret: 4, quotes: false), .passThrough, "prose: quotes are punctuation")
    }

    func testOpenerOverASelectionWraps() {
        XCTAssertEqual(decide("(", "abc", caret: 0, length: 3), .wrap(open: "(", close: ")"))
        XCTAssertEqual(decide("`", "abc", caret: 1, length: 1), .wrap(open: "`", close: "`"))
    }

    func testWrappingAndPairingAreSeparateSwitches() {
        XCTAssertEqual(
            decide("[", "abc", caret: 0, length: 3, pairs: false), .wrap(open: "[", close: "]"),
            "pairing off: a selection is still wrapped")
        XCTAssertEqual(decide("(", "", caret: 0, pairs: false), .passThrough, "pairing off: a caret types one character")
        XCTAssertEqual(decide(")", "()", caret: 1, pairs: false), .passThrough, "pairing off: nothing to step over")
        XCTAssertEqual(decide("\"", "x = ", caret: 4, pairs: false), .passThrough)
        XCTAssertEqual(decide("(", "abc", caret: 0, length: 3, wraps: false), .passThrough, "wrapping off: the selection is replaced")
        XCTAssertEqual(decide("(", "", caret: 0, wraps: false), .insertPair(open: "(", close: ")"), "wrapping off: pairing still on")
    }

    func testAQuoteWrapsASelectionEvenWhereQuotesNeverPair() {
        XCTAssertEqual(decide("\"", "say hello", caret: 4, length: 5, quotes: false), .wrap(open: "\"", close: "\""))
        XCTAssertEqual(decide("'", "say hello", caret: 4, length: 5, quotes: false), .wrap(open: "'", close: "'"))
    }

    func testACallersMarksWrapASelectionAndNothingElse() {
        XCTAssertEqual(decide("*", "bold", caret: 0, length: 4, marks: AutoClose.markdownMarks), .wrap(open: "*", close: "*"))
        XCTAssertEqual(decide("_", "bold", caret: 0, length: 4, marks: AutoClose.markdownMarks), .wrap(open: "_", close: "_"))
        XCTAssertEqual(decide("~", "bold", caret: 0, length: 4, marks: AutoClose.markdownMarks), .wrap(open: "~", close: "~"))
        XCTAssertEqual(decide("*", "bold", caret: 0, length: 4), .passThrough, "no marks given: `*` is a character like any other")
        XCTAssertEqual(decide("*", "a ", caret: 2, marks: AutoClose.markdownMarks), .passThrough, "a mark never pairs at a caret")
        XCTAssertEqual(decide("#", "bold", caret: 0, length: 4, marks: AutoClose.markdownMarks), .passThrough)
    }

    func testASelectionWithNoLetterOrDigitIsReplacedNotWrapped() {
        XCTAssertEqual(decide("'", "don\"t", caret: 3, length: 1), .passThrough, "a stray quote swapped for the right one")
        XCTAssertEqual(decide("[", "f(x)", caret: 1, length: 1), .passThrough, "one bracket swapped for another")
        XCTAssertEqual(decide("(", "a  b", caret: 1, length: 2), .passThrough, "spaces")
        XCTAssertEqual(decide("(", "a 1 b", caret: 1, length: 3), .wrap(open: "(", close: ")"), "a digit is text")
        XCTAssertEqual(decide("(", "a é b", caret: 2, length: 1), .wrap(open: "(", close: ")"), "so is any letter")
    }

    func testBackspaceBetweenAnEmptyPairRemovesBoth() {
        XCTAssertTrue(AutoClose.deletesPair(in: "()", at: 1))
        XCTAssertTrue(AutoClose.deletesPair(in: "''", at: 1))
        XCTAssertFalse(AutoClose.deletesPair(in: "(x)", at: 1))
        XCTAssertFalse(AutoClose.deletesPair(in: "()", at: 0), "at the very start there is no pair behind the caret")
        XCTAssertFalse(AutoClose.deletesPair(in: "(]", at: 1), "mismatched closer")
    }

    func testMultiCharacterInputAndUnknownCharactersPassThrough() {
        XCTAssertEqual(decide("ab", "", caret: 0), .passThrough)
        XCTAssertEqual(decide("x", "", caret: 0), .passThrough)
    }
}
