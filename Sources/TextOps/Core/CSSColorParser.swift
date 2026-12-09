//
//  CSSColorParser.swift
//  TextOps
//
//  Reads one CSS colour literal: hex, rgb(), hsl(), hwb() or a name, both syntaxes.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Parses one CSS colour literal by the grammar of CSS Color Module Level 4:
///
/// - hex (§5.2): `#rgb`, `#rgba`, `#rrggbb`, `#rrggbbaa`
/// - `rgb()` / `rgba()` (§5.1): the legacy comma form, whose three channels are all numbers or all
///   percentages, and the modern space form, which mixes them, allows `none` and takes the alpha
///   after a `/`; channels clamp to 0...255
/// - `hsl()` / `hsla()` (§7): the hue a number of degrees or an angle (`deg`, `rad`, `grad`,
///   `turn`); legacy saturation and lightness must be percentages, modern ones may be numbers
/// - `hwb()` (§8): modern syntax only; whiteness plus blackness of 100% or more is a grey
/// - a named colour (§6.1) or `transparent`
///
/// Function names are case-insensitive, as CSS's are. The alpha is a number or a percentage and
/// clamps to 0...1. Anything the grammar does not allow is nil, so a scanner never chips a
/// function call that only looks like a colour.
public enum CSSColorParser {

    /// The colour and notation of `literal`, which must be the whole literal (no surrounding
    /// text, though leading and trailing spaces are ignored), or nil.
    public static func parse(_ literal: String) -> (color: CSSColor, notation: CSSColorNotation)? {
        let s = literal.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { return parseHex(s) }
        if let open = s.firstIndex(of: "("), s.hasSuffix(")") {
            let name = String(s[..<open])
            let inner = String(s[s.index(after: open)..<s.index(before: s.endIndex)])
            return parseFunction(name: name, arguments: inner)
        }
        guard let color = CSSNamedColors.color(named: s) else { return nil }
        return (color, .named(s))
    }

    // MARK: - Hex

    static func parseHex(_ s: String) -> (CSSColor, CSSColorNotation)? {
        let digits = Array(s.dropFirst())
        guard [3, 4, 6, 8].contains(digits.count), digits.allSatisfy(\.isHexDigit) else { return nil }
        let values = digits.map { Int(String($0), radix: 16)! }
        let channels: [Int] =
            digits.count <= 4
            ? values.map { $0 * 17 }
            : stride(from: 0, to: values.count, by: 2).map { values[$0] * 16 + values[$0 + 1] }
        let alpha = channels.count == 4 ? Double(channels[3]) / 255 : 1
        let letters = digits.filter(\.isLetter)
        let uppercase = !letters.isEmpty && letters.allSatisfy(\.isUppercase)
        return (CSSColor(bytes: channels[0], channels[1], channels[2], alpha: alpha), .hex(digits: digits.count, uppercase: uppercase))
    }

    // MARK: - Functions

    static func parseFunction(name: String, arguments: String) -> (CSSColor, CSSColorNotation)? {
        guard let args = Arguments(arguments) else { return nil }
        switch name.lowercased() {
        case "rgb", "rgba": return parseRGB(name: name, args)
        case "hsl", "hsla": return parseHSL(name: name, args)
        case "hwb": return args.legacy ? nil : parseHWB(name: name, args)
        default: return nil
        }
    }

    static func parseRGB(name: String, _ a: Arguments) -> (CSSColor, CSSColorNotation)? {
        let channels = a.channels.map { Value($0) }
        guard channels.allSatisfy({ $0 != nil }) else { return nil }
        let values = channels.map { $0! }
        if a.legacy {
            // Legacy: all numbers or all percentages; no `none`.
            let percents = values.filter { $0.kind == .percent }.count
            guard percents == 0 || percents == 3, values.allSatisfy({ $0.kind == .number || $0.kind == .percent }) else { return nil }
        } else {
            guard values.allSatisfy({ $0.kind == .number || $0.kind == .percent || $0.kind == .none }) else { return nil }
        }
        guard let alpha = a.alphaValue() else { return nil }
        let units = values.map { v -> Double in
            switch v.kind {
            case .percent: v.number / 100
            case .none: 0
            default: v.number / 255
            }
        }
        let style = CSSColorNotation.RGBStyle(
            name: name, legacy: a.legacy, percent: values.contains { $0.kind == .percent },
            hasAlpha: a.alpha != nil, alphaPercent: a.alphaIsPercent)
        return (CSSColor(red: units[0], green: units[1], blue: units[2], alpha: alpha), .rgb(style))
    }

    static func parseHSL(name: String, _ a: Arguments) -> (CSSColor, CSSColorNotation)? {
        guard let (hue, unit) = a.hue(), let sat = a.percentage(1), let light = a.percentage(2), let alpha = a.alphaValue() else {
            return nil
        }
        let style = CSSColorNotation.HueStyle(
            name: name, legacy: a.legacy, hueUnit: unit, hasAlpha: a.alpha != nil, alphaPercent: a.alphaIsPercent)
        return (CSSColorMath.hsl(hue: hue, saturation: sat, lightness: light, alpha: alpha), .hsl(style))
    }

    static func parseHWB(name: String, _ a: Arguments) -> (CSSColor, CSSColorNotation)? {
        guard let (hue, unit) = a.hue(), let white = a.percentage(1), let black = a.percentage(2), let alpha = a.alphaValue() else {
            return nil
        }
        let style = CSSColorNotation.HueStyle(
            name: name, legacy: false, hueUnit: unit, hasAlpha: a.alpha != nil, alphaPercent: a.alphaIsPercent)
        return (CSSColorMath.hwb(hue: hue, whiteness: white, blackness: black, alpha: alpha), .hwb(style))
    }

    // MARK: - Arguments

    /// A function's arguments split by its syntax: three channel tokens and an optional alpha,
    /// with `legacy` true for the comma form.
    struct Arguments {
        let channels: [String]
        let alpha: String?
        let legacy: Bool

        init?(_ inner: String) {
            let text = inner.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.contains(",") {
                guard !text.contains("/") else { return nil }
                let parts = text.split(separator: ",", omittingEmptySubsequences: false).map {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                guard parts.count == 3 || parts.count == 4, parts.allSatisfy({ !$0.isEmpty && !$0.contains(" ") }) else { return nil }
                guard !parts.contains(where: { $0.lowercased() == "none" }) else { return nil }
                channels = Array(parts.prefix(3))
                alpha = parts.count == 4 ? parts[3] : nil
                legacy = true
            } else {
                let halves = text.split(separator: "/", omittingEmptySubsequences: false)
                guard halves.count == 1 || halves.count == 2 else { return nil }
                let tokens = halves[0].split(whereSeparator: { $0.isWhitespace }).map(String.init)
                guard tokens.count == 3 else { return nil }
                channels = tokens
                if halves.count == 2 {
                    let a = halves[1].trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !a.isEmpty, !a.contains(where: \.isWhitespace) else { return nil }
                    alpha = a
                } else {
                    alpha = nil
                }
                legacy = false
            }
        }

        var alphaIsPercent: Bool { alpha?.hasSuffix("%") == true }

        /// The alpha in 0...1 (1 when absent), or nil when it is not a number or percentage.
        func alphaValue() -> Double? {
            guard let alpha else { return 1 }
            guard let v = Value(alpha) else { return nil }
            switch v.kind {
            case .number: return v.number
            case .percent: return v.number / 100
            case .none: return legacy ? nil : 0
            case .angle: return nil
            }
        }

        /// The hue in degrees and its unit as written ("" for a bare number).
        func hue() -> (Double, String)? {
            guard let v = Value(channels[0]) else { return nil }
            switch v.kind {
            case .number: return (v.number, "")
            case .angle: return (v.number * CSSColorMath.degreesPer(v.unit), v.unit)
            case .none: return legacy ? nil : (0, "")
            case .percent: return nil
            }
        }

        /// Channel `i` as a fraction: a percentage, or in the modern form a bare number of percent.
        func percentage(_ i: Int) -> Double? {
            guard let v = Value(channels[i]) else { return nil }
            switch v.kind {
            case .percent: return v.number / 100
            case .number: return legacy ? nil : v.number / 100
            case .none: return legacy ? nil : 0
            case .angle: return nil
            }
        }
    }

    /// One argument token: a CSS `<number>`, a `<percentage>`, an `<angle>` or `none`.
    struct Value: Equatable {
        enum Kind { case number, percent, angle, none }
        let kind: Kind
        let number: Double
        let unit: String

        init?(_ token: String) {
            let t = token.lowercased()
            if t == "none" {
                kind = .none; number = 0; unit = ""
                return
            }
            guard let (n, rest) = Self.leadingNumber(t) else { return nil }
            number = n
            switch rest {
            case "": kind = .number; unit = ""
            case "%": kind = .percent; unit = "%"
            case "deg", "rad", "grad", "turn": kind = .angle; unit = rest
            default: return nil
            }
        }

        /// A CSS `<number>` at the start of `t`: an optional sign, digits with an optional
        /// fraction (or a fraction alone, `.5`), an optional exponent. Returns it and the rest.
        static func leadingNumber(_ t: String) -> (Double, String)? {
            let chars = Array(t)
            var i = 0
            if i < chars.count, chars[i] == "+" || chars[i] == "-" { i += 1 }
            var digits = 0
            while i < chars.count, chars[i].isASCII, chars[i].isNumber { i += 1; digits += 1 }
            if i < chars.count, chars[i] == "." {
                i += 1
                var fraction = 0
                while i < chars.count, chars[i].isASCII, chars[i].isNumber { i += 1; fraction += 1 }
                guard fraction > 0 else { return nil }
                digits += fraction
            }
            guard digits > 0 else { return nil }
            if i < chars.count, chars[i] == "e" {
                var j = i + 1
                if j < chars.count, chars[j] == "+" || chars[j] == "-" { j += 1 }
                var exp = 0
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1; exp += 1 }
                if exp > 0 { i = j }
            }
            guard let n = Double(String(chars[0..<i])) else { return nil }
            return (n, String(chars[i...]))
        }
    }
}
