//
//  CSSColorParserTests.swift
//  TextOpsTests
//
//  Tests for `CSSColorParser`: every syntax of CSS Color 4's hex, rgb(), hsl(), hwb() and
//  names, against the values the spec gives, and the forms the grammar refuses.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import XCTest
@testable import TextOps

/// Tests for `CSSColorParser`. Expected values are the spec's own (CSS Color 4 §5–§8 examples
/// and the named-colour table) or computed by its sample code.
final class CSSColorParserTests: XCTestCase {

    private func bytes(_ s: String) -> [Int]? {
        guard let (c, _) = CSSColorParser.parse(s) else { return nil }
        let b = c.bytes
        return [b.red, b.green, b.blue, c.alphaByte]
    }

    func testHexLengths() {
        XCTAssertEqual(bytes("#f00"), [255, 0, 0, 255])
        XCTAssertEqual(bytes("#f008"), [255, 0, 0, 136])
        XCTAssertEqual(bytes("#c62222"), [198, 34, 34, 255])
        XCTAssertEqual(bytes("#C6222280"), [198, 34, 34, 128])
        XCTAssertNil(bytes("#ff"))
        XCTAssertNil(bytes("#fffff"))
        XCTAssertNil(bytes("#fffffff"))
        XCTAssertNil(bytes("#ggg"))
        XCTAssertEqual(CSSColorParser.parse("#ABC")?.notation, .hex(digits: 3, uppercase: true))
        XCTAssertEqual(CSSColorParser.parse("#aBc")?.notation, .hex(digits: 3, uppercase: false))
    }

    func testRGBLegacyAndModern() {
        XCTAssertEqual(bytes("rgb(198, 34, 34)"), [198, 34, 34, 255])
        XCTAssertEqual(bytes("rgba(0, 0, 0, 0.5)"), [0, 0, 0, 128])
        XCTAssertEqual(bytes("rgba(0,0,0,50%)"), [0, 0, 0, 128])
        XCTAssertEqual(bytes("rgb(100%, 0%, 0%)"), [255, 0, 0, 255])
        XCTAssertEqual(bytes("rgb(198 34 34)"), [198, 34, 34, 255])
        XCTAssertEqual(bytes("rgb(198 34 34 / .25)"), [198, 34, 34, 64])
        XCTAssertEqual(bytes("RGB(100% 50% 0)"), [255, 128, 0, 255], "the modern form mixes numbers and percentages")
        XCTAssertEqual(bytes("rgb(none 255 none)"), [0, 255, 0, 255], "`none` is zero in the modern form")
        XCTAssertEqual(bytes("rgba(300, -20, 128)"), [255, 0, 128, 255], "channels clamp")
        XCTAssertEqual(bytes("rgb(1e2, 0, 0)"), [100, 0, 0, 255], "an exponent is a CSS number")
        // rgb and rgba take the same grammar (§5.1).
        XCTAssertEqual(bytes("rgb(0, 0, 0, 0.5)"), [0, 0, 0, 128])
        XCTAssertEqual(bytes("rgba(0 0 0)"), [0, 0, 0, 255])
    }

    func testRGBRefusals() {
        XCTAssertNil(bytes("rgb(100%, 0, 0)"), "the legacy form does not mix percentages and numbers")
        XCTAssertNil(bytes("rgb(none, 0, 0)"), "`none` is modern-only")
        XCTAssertNil(bytes("rgb(1, 2)"))
        XCTAssertNil(bytes("rgb(1, 2, 3, 4, 5)"))
        XCTAssertNil(bytes("rgb(1 2 3, 4)"))
        XCTAssertNil(bytes("rgb(x, y, z)"))
        XCTAssertNil(bytes("rgb(1 2 3 4)"), "the modern alpha needs its slash")
        XCTAssertNil(bytes("rgb(10deg 2 3)"))
        XCTAssertNil(bytes("rgb(1, 2, 3,)"))
        XCTAssertNil(bytes("rgb(.)"))
    }

    func testHSL() {
        // §7: hsl(120deg 100% 50%) is lime; hsl(0 100% 50%) red; legacy forms the same.
        XCTAssertEqual(bytes("hsl(120deg 100% 50%)"), [0, 255, 0, 255])
        XCTAssertEqual(bytes("hsl(0, 100%, 50%)"), [255, 0, 0, 255])
        XCTAssertEqual(bytes("hsla(240, 100%, 50%, 0.5)"), [0, 0, 255, 128])
        XCTAssertEqual(bytes("hsl(0.5turn 100% 50%)"), [0, 255, 255, 255])
        XCTAssertEqual(bytes("hsl(200grad 100% 50%)"), [0, 255, 255, 255])
        XCTAssertEqual(bytes("hsl(3.14159rad 100% 50%)"), [0, 255, 255, 255])
        XCTAssertEqual(bytes("hsl(-120 100% 50%)"), [0, 0, 255, 255], "a negative hue wraps")
        XCTAssertEqual(bytes("hsl(0 0% 50%)"), [128, 128, 128, 255])
        XCTAssertEqual(bytes("hsl(0 100 50)"), [255, 0, 0, 255], "modern saturation and lightness may be numbers")
        XCTAssertNil(bytes("hsl(0, 100, 50)"), "legacy saturation and lightness must be percentages")
        XCTAssertNil(bytes("hsl(10%, 100%, 50%)"), "a hue is not a percentage")
        if case .hsl(let style) = CSSColorParser.parse("hsla(10deg, 20%, 30%, 40%)")?.notation {
            XCTAssertEqual(style, .init(name: "hsla", legacy: true, hueUnit: "deg", hasAlpha: true, alphaPercent: true))
        } else {
            XCTFail("hsla notation")
        }
    }

    func testHWB() {
        // §8 examples: hwb(0 0% 0%) is red; whiteness + blackness ≥ 100% is grey.
        XCTAssertEqual(bytes("hwb(0 0% 0%)"), [255, 0, 0, 255])
        XCTAssertEqual(bytes("hwb(120 20% 20%)"), [51, 204, 51, 255])
        XCTAssertEqual(bytes("hwb(0 60% 60%)"), [128, 128, 128, 255])
        XCTAssertEqual(bytes("hwb(0 100% 0% / 50%)"), [255, 255, 255, 128])
        XCTAssertNil(bytes("hwb(0, 0%, 0%)"), "hwb has no legacy comma form")
    }

    func testNames() {
        XCTAssertEqual(bytes("tomato"), [255, 99, 71, 255])
        XCTAssertEqual(bytes("RebeccaPurple"), [102, 51, 153, 255])
        XCTAssertEqual(bytes("transparent"), [0, 0, 0, 0])
        XCTAssertNil(bytes("currentcolor"))
        XCTAssertNil(bytes("reddish"))
        XCTAssertEqual(CSSNamedColors.table.count, 148, "CSS Color 4 lists 148 named colours")
    }
}
