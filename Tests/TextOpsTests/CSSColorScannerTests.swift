//
//  CSSColorScannerTests.swift
//  TextOpsTests
//
//  Tests for `CSSColorScanner`: which literals count in a stylesheet and which in code.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// Tests for `CSSColorScanner`.
final class CSSColorScannerTests: XCTestCase {

    private func found(_ text: String, stylesheet: Bool) -> [String] {
        let ns = text as NSString
        return CSSColorScanner.literals(
            in: ns, range: NSRange(location: 0, length: ns.length), bareHex: stylesheet, namedColors: stylesheet
        )
        .map { ns.substring(with: $0.range) }
    }

    func testStylesheet() {
        let css = """
            .red { color: red; background: #fff; border: 1px solid rgb(0 0 0 / 50%); }
            a:hover { outline-color: hsl(10, 20%, 30%) }
            $brand: Tomato;
            .x { box-shadow: 0 0 2px rgba(0,0,0,.2), inset 0 0 0 1px hwb(0 0% 0%); }
            """
        XCTAssertEqual(
            found(css, stylesheet: true),
            ["red", "#fff", "rgb(0 0 0 / 50%)", "hsl(10, 20%, 30%)", "Tomato", "rgba(0,0,0,.2)", "hwb(0 0% 0%)"])
    }

    func testNamesOnlyInAValue() {
        XCTAssertEqual(found(".red, #main { --red: 1; }", stylesheet: true), [], "selectors and custom property names are not colours")
        XCTAssertEqual(found("li:first-child { }", stylesheet: true), [])
        XCTAssertEqual(found("$map: (red: #f00, blue: #00f);", stylesheet: true), ["#f00", "#00f"], "a map key is not a value")
        XCTAssertEqual(found("@include tint(red);", stylesheet: true), [], "no colon before it on the line")
        XCTAssertEqual(found("content: \"red\"; color: white", stylesheet: true), ["white"], "quoted text is not a name")
        XCTAssertEqual(found("color: red-ish; color: darkred", stylesheet: true), ["darkred"])
        XCTAssertEqual(found("color: red", stylesheet: false), [], "names only in stylesheets")
    }

    func testNamesInCommentsAreProse() {
        let css = """
            /* ---- Logos (gallery): a centred row of marks, grey until the pointer
             * rests on one: white then. ---- */
            .logos { color: grey; } /* note: red */ a { color: blue }
            // scss: black
            .x { background: url(http://example.com/a.png) white; }
            """
        XCTAssertEqual(found(css, stylesheet: true), ["grey", "blue", "white"])
    }

    func testHexContext() {
        XCTAssertEqual(found("fixes #123 and #abc", stylesheet: false), [], "outside stylesheets a bare #hex is an issue or id")
        XCTAssertEqual(found("let c = \"#ff0000\"; let d = '#abc'", stylesheet: false), ["#ff0000", "#abc"])
        XCTAssertEqual(
            found("&#123; a#fff #fffff #ffffffff", stylesheet: true), ["#ffffffff"], "entities, glued and 5-digit runs are not colours")
        XCTAssertEqual(found("#ffg", stylesheet: true), [])
    }

    func testHexShapedIdsAreNotColours() {
        let css =
            "#edd-tax-classes-wrapper {\n    margin: 0;\n}\n#add {\n    color: #add;\n}\n#fed:hover,\n#bad .x { border: 1px solid #c3c4c7 }"
        XCTAssertEqual(found(css, stylesheet: true), ["#add", "#c3c4c7"], "only the values; every id is skipped")
        XCTAssertEqual(found("<p id=\"x\" class=\"#edd-tax\">", stylesheet: false), [], "a hyphen continues a name in markup too")
        let gradient = "a {\n  background: linear-gradient(\n    #fff,\n    #000\n  );\n}"
        XCTAssertEqual(found(gradient, stylesheet: true), ["#fff", "#000"], "a value over several lines still counts")
    }

    func testFunctionsAnywhere() {
        XCTAssertEqual(found("const c = { fill: rgb(12, 34, 56) }", stylesheet: false), ["rgb(12, 34, 56)"])
        XCTAssertEqual(
            found("rgb(x, y, z) torgb(1,2,3) rgba(var(--c), .5)", stylesheet: false), [],
            "variables, longer names and nesting are not literals")
    }

    func testLiteralAtIndex() {
        let ns = "a { color: rgb(1 2 3); }" as NSString
        let start = ns.range(of: "rgb").location
        XCTAssertEqual(CSSColorScanner.literal(at: start + 4, in: ns, bareHex: true, namedColors: true)?.range.location, start)
        XCTAssertEqual(
            CSSColorScanner.literal(at: start + 10, in: ns, bareHex: true, namedColors: true)?.range.location, start, "the end counts")
        XCTAssertNil(CSSColorScanner.literal(at: 1, in: ns, bareHex: true, namedColors: true))
    }
}
