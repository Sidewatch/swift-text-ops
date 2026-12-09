//
//  CSSColorFormatterTests.swift
//  TextOpsTests
//
//  Tests for `CSSColorFormatter`: an unchanged colour writes back as it was written, and an
//  edited one keeps the literal's spelling.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// Tests for `CSSColorFormatter` and `HSVColor`.
final class CSSColorFormatterTests: XCTestCase {

    /// Parses `s`, applies `change`, writes it back in the same notation.
    private func edit(_ s: String, _ change: (inout CSSColor) -> Void = { _ in }) -> String? {
        guard var (c, n) = CSSColorParser.parse(s) else { return nil }
        change(&c)
        return CSSColorFormatter.format(c, as: n)
    }

    func testUnchangedRoundTrips() {
        for s in [
            "#fff", "#FFF", "#ffff", "#c62222", "#C6222280", "rgb(198, 34, 34)", "rgba(0, 0, 0, 0.5)", "rgb(198 34 34)",
            "rgb(198 34 34 / 0.25)", "rgb(100%, 50%, 0%)", "rgb(0 0 0 / 50%)", "hsl(0, 100%, 50%)", "hsla(240, 100%, 50%, 0.5)",
            "hsl(120deg 100% 25%)", "hwb(120 20% 20%)", "tomato", "transparent", "rgba(0, 0, 0, 1)",
        ] {
            XCTAssertEqual(edit(s), s, s)
        }
    }

    func testHexKeepsLengthAndCase() {
        XCTAssertEqual(edit("#FFF") { $0.red = 0 }, "#0FF")
        XCTAssertEqual(edit("#fff") { $0.red = 0.5 }, "#80ffff", "a short form grows when a channel needs two digits")
        XCTAssertEqual(edit("#fff") { $0.alpha = 0.6 }, "#fff9", "a short form gains a short alpha")
        XCTAssertEqual(edit("#ffffff") { $0.alpha = 0.5 }, "#ffffff80")
        XCTAssertEqual(edit("#ffffff80") { $0.alpha = 1 }, "#ffffffff", "an 8-digit literal keeps its alpha pair")
    }

    func testFunctionsKeepTheirSpelling() {
        XCTAssertEqual(edit("rgb(198, 34, 34)") { $0.alpha = 0.5 }, "rgba(198, 34, 34, 0.5)", "legacy rgb gaining alpha is rgba")
        XCTAssertEqual(edit("RGB(198, 34, 34)") { $0.alpha = 0.5 }, "RGBA(198, 34, 34, 0.5)")
        XCTAssertEqual(edit("rgb(198 34 34)") { $0.alpha = 0.5 }, "rgb(198 34 34 / 0.5)")
        XCTAssertEqual(edit("rgb(0 0 0 / 50%)") { $0.alpha = 0.25 }, "rgb(0 0 0 / 25%)")
        XCTAssertEqual(edit("rgb(100%, 0%, 0%)") { $0.green = 0.5 }, "rgb(100%, 50%, 0%)")
        XCTAssertEqual(edit("hsl(0, 100%, 50%)") { $0 = CSSColor(red: 0, green: 0, blue: 1) }, "hsl(240, 100%, 50%)")
        XCTAssertEqual(edit("hsl(0deg 100% 50%)") { $0 = CSSColor(red: 0, green: 1, blue: 0) }, "hsl(120deg 100% 50%)")
        XCTAssertEqual(edit("hsl(0turn 100% 50%)") { $0 = CSSColor(red: 0, green: 1, blue: 1) }, "hsl(0.5turn 100% 50%)")
        XCTAssertEqual(edit("hwb(0 0% 0%)") { $0 = CSSColor(bytes: 128, 128, 128) }, "hwb(0 50.2% 49.8%)")
    }

    func testNamesStayNamesOnlyWhileExact() {
        XCTAssertEqual(edit("Tomato"), "Tomato")
        XCTAssertEqual(edit("tomato") { $0.red = 0 }, "#006347")
        XCTAssertEqual(edit("red") { $0.alpha = 0.5 }, "#ff000080")
    }

    func testNotationCycle() {
        let c = CSSColor(bytes: 198, 34, 34)
        var n = CSSColorNotation.hex(digits: 6, uppercase: false)
        var seen: [String] = []
        for _ in 0..<4 {
            seen.append(CSSColorFormatter.format(c, as: n))
            n = n.next
        }
        XCTAssertEqual(seen, ["#c62222", "rgb(198, 34, 34)", "hsl(0, 70.7%, 45.5%)", "hwb(0 13.3% 22.4%)"])
        XCTAssertEqual(n, .hex(digits: 6, uppercase: false), "the cycle comes back to hex")
    }

    func testHSVRoundTripAndHue() {
        for (r, g, b) in [(198, 34, 34), (0, 0, 0), (255, 255, 255), (12, 200, 90), (128, 0, 255)] {
            let c = CSSColor(bytes: r, g, b, alpha: 0.4)
            XCTAssertTrue(HSVColor(c).color.sameBytes(as: c), "\(r) \(g) \(b)")
        }
        XCTAssertEqual(HSVColor(CSSColor(bytes: 0, 0, 255)).hue, 240, accuracy: 0.001)
        XCTAssertEqual(HSVColor(CSSColor(bytes: 128, 128, 128), keepingHue: 200).hue, 200, "a grey keeps the picker's hue")
        XCTAssertEqual(HSVColor(hue: 360, saturation: 1, value: 1).hue, 0)
    }
}
