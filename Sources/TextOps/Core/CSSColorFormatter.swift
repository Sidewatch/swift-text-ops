//
//  CSSColorFormatter.swift
//  TextOps
//
//  Writes a colour as CSS in a given notation, the way the literal it came from was written.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// Writes a ``CSSColor`` back as CSS in a ``CSSColorNotation``, so an edited literal keeps its
/// author's spelling:
///
/// - hex keeps its length and case where the colour allows: a short form stays short while every
///   channel is a doubled digit, and grows to 8 (or 4) digits when an alpha below 1 appears
/// - `rgb()` keeps its commas or spaces, its percentages, its `rgba` name; a legacy `rgb` that
///   gains an alpha becomes `rgba`, as the comma form has always been written
/// - `hsl()` and `hwb()` keep their hue unit; saturation, lightness, whiteness and blackness are
///   written as percentages
/// - a name stays a name while it still names the colour exactly; otherwise it becomes hex
///
/// Channels are rounded for reading: rgb to whole numbers (percentages to one decimal), hues to
/// whole degrees, other percentages to one decimal, alpha to two decimals; trailing zeros go.
public enum CSSColorFormatter {

    /// `color` written in `notation`.
    public static func format(_ color: CSSColor, as notation: CSSColorNotation) -> String {
        switch notation {
        case .hex(let digits, let upper): hex(color, digits: digits, uppercase: upper)
        case .rgb(let style): rgb(color, style)
        case .hsl(let style): hsl(color, style)
        case .hwb(let style): hwb(color, style)
        case .named(let name):
            CSSNamedColors.name(name, matches: color) ? name : hex(color, digits: 6, uppercase: false)
        }
    }

    // MARK: - Hex

    static func hex(_ c: CSSColor, digits: Int, uppercase: Bool) -> String {
        let (r, g, b) = c.bytes
        let a = c.alphaByte
        let needsAlpha = a < 255 || digits == 4 || digits == 8
        let channels = needsAlpha ? [r, g, b, a] : [r, g, b]
        let short = (digits == 3 || digits == 4) && channels.allSatisfy { $0 % 17 == 0 }
        let body = channels.map { short ? String($0 / 17, radix: 16) : twoDigits($0) }.joined()
        return "#" + (uppercase ? body.uppercased() : body)
    }

    private static func twoDigits(_ v: Int) -> String {
        let s = String(v, radix: 16)
        return s.count == 1 ? "0" + s : s
    }

    // MARK: - Functions

    static func rgb(_ c: CSSColor, _ style: CSSColorNotation.RGBStyle) -> String {
        let channels = [c.red, c.green, c.blue].map { style.percent ? number($0 * 100, decimals: 1) + "%" : number($0 * 255, decimals: 0) }
        var name = style.name
        if style.legacy, alphaShown(c, hasAlpha: style.hasAlpha), name.lowercased() == "rgb" {
            name += name == "RGB" ? "A" : "a"
        }
        return function(name, channels, alpha: c.alpha, hasAlpha: style.hasAlpha, alphaPercent: style.alphaPercent, legacy: style.legacy)
    }

    static func hsl(_ c: CSSColor, _ style: CSSColorNotation.HueStyle) -> String {
        let (h, s, l) = CSSColorMath.toHSL(c)
        var name = style.name
        if style.legacy, alphaShown(c, hasAlpha: style.hasAlpha), name.lowercased() == "hsl" {
            name += name == "HSL" ? "A" : "a"
        }
        let parts = [hue(h, unit: style.hueUnit), percent(s), percent(l)]
        return function(name, parts, alpha: c.alpha, hasAlpha: style.hasAlpha, alphaPercent: style.alphaPercent, legacy: style.legacy)
    }

    static func hwb(_ c: CSSColor, _ style: CSSColorNotation.HueStyle) -> String {
        let (h, w, b) = CSSColorMath.toHWB(c)
        let parts = [hue(h, unit: style.hueUnit), percent(w), percent(b)]
        return function(style.name, parts, alpha: c.alpha, hasAlpha: style.hasAlpha, alphaPercent: style.alphaPercent, legacy: false)
    }

    /// Whether the alpha is written: the literal carried one, or the colour is now translucent.
    private static func alphaShown(_ c: CSSColor, hasAlpha: Bool) -> Bool {
        hasAlpha || number(c.alpha, decimals: 2) != "1"
    }

    private static func function(
        _ name: String, _ parts: [String], alpha: Double, hasAlpha: Bool, alphaPercent: Bool, legacy: Bool
    ) -> String {
        var parts = parts
        let a = CSSColor(red: 0, green: 0, blue: 0, alpha: alpha)
        let showAlpha = alphaShown(a, hasAlpha: hasAlpha)
        let alphaText = alphaPercent ? number(alpha * 100, decimals: 0) + "%" : number(alpha, decimals: 2)
        if legacy {
            if showAlpha { parts.append(alphaText) }
            return name + "(" + parts.joined(separator: ", ") + ")"
        }
        return name + "(" + parts.joined(separator: " ") + (showAlpha ? " / " + alphaText : "") + ")"
    }

    private static func hue(_ degrees: Double, unit: String) -> String {
        switch unit {
        case "", "deg": number(degrees, decimals: 0) + unit
        case "turn": number(degrees / 360, decimals: 3) + unit
        default: number(degrees / CSSColorMath.degreesPer(unit), decimals: 2) + unit
        }
    }

    private static func percent(_ fraction: Double) -> String { number(fraction * 100, decimals: 1) + "%" }

    /// `v` rounded to `decimals` places, trailing zeros and a trailing point removed, never "-0".
    static func number(_ v: Double, decimals: Int) -> String {
        let scale = pow(10, Double(decimals))
        let rounded = (v * scale).rounded() / scale
        var s = String(format: "%.\(decimals)f", rounded == 0 ? 0 : rounded)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s
    }
}
