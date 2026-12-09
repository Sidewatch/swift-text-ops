//
//  CSSColorNotation.swift
//  TextOps
//
//  How a CSS colour literal was written, so an edited colour is written back the same way.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// How a CSS colour literal was written: its function, its syntax (the legacy comma form or
/// CSS Color 4's spaces and slash), whether it carried an alpha and in what unit. The
/// formatter writes an edited colour back in the same notation, so `rgba(0, 0, 0, .5)` stays
/// an `rgba` with commas and `#FFF` stays short and upper case where the colour allows.
public enum CSSColorNotation: Equatable, Hashable, Sendable {
    /// `#rgb`, `#rgba`, `#rrggbb` or `#rrggbbaa`: `digits` is 3, 4, 6 or 8.
    case hex(digits: Int, uppercase: Bool)
    /// `rgb()` / `rgba()`. `percent`: the channels were percentages.
    case rgb(RGBStyle)
    /// `hsl()` / `hsla()`.
    case hsl(HueStyle)
    /// `hwb()` (CSS Color 4; space syntax only).
    case hwb(HueStyle)
    /// A named colour (`tomato`, `transparent`), as it was spelled.
    case named(String)

    /// The parts of an `rgb()` literal's spelling.
    public struct RGBStyle: Equatable, Hashable, Sendable {
        /// `rgb` or `rgba`, in the case it was written.
        public var name: String
        /// Commas between the arguments (`rgb(1, 2, 3)`) rather than spaces and a slash.
        public var legacy: Bool
        /// Channels written as percentages.
        public var percent: Bool
        /// The literal carried an alpha; one is also written whenever the alpha is below 1.
        public var hasAlpha: Bool
        /// The alpha was a percentage (`/ 50%`) rather than a number (`/ 0.5`).
        public var alphaPercent: Bool

        public init(name: String = "rgb", legacy: Bool = true, percent: Bool = false, hasAlpha: Bool = false, alphaPercent: Bool = false) {
            self.name = name
            self.legacy = legacy
            self.percent = percent
            self.hasAlpha = hasAlpha
            self.alphaPercent = alphaPercent
        }
    }

    /// The parts of an `hsl()` or `hwb()` literal's spelling.
    public struct HueStyle: Equatable, Hashable, Sendable {
        /// `hsl`, `hsla` or `hwb`, in the case it was written.
        public var name: String
        /// Commas between the arguments (`hsl()` / `hsla()` only).
        public var legacy: Bool
        /// The hue's unit as written: "" (a bare number of degrees), `deg`, `rad`, `grad` or `turn`.
        public var hueUnit: String
        public var hasAlpha: Bool
        public var alphaPercent: Bool

        public init(name: String = "hsl", legacy: Bool = true, hueUnit: String = "", hasAlpha: Bool = false, alphaPercent: Bool = false) {
            self.name = name
            self.legacy = legacy
            self.hueUnit = hueUnit
            self.hasAlpha = hasAlpha
            self.alphaPercent = alphaPercent
        }
    }

    /// The notations a picker cycles through from this one, VS Code's order: hex, then
    /// `rgb()`, then `hsl()`, then `hwb()`, then back. A named colour joins the cycle as hex.
    public var next: CSSColorNotation {
        switch self {
        case .hex(_, let upper): .rgb(RGBStyle(name: upper ? "RGB" : "rgb"))
        case .rgb(let s): .hsl(HueStyle(name: s.name.first?.isUppercase == true ? "HSL" : "hsl", legacy: s.legacy))
        case .hsl(let s): .hwb(HueStyle(name: s.name.first?.isUppercase == true ? "HWB" : "hwb", legacy: false))
        case .hwb(let s): .hex(digits: 6, uppercase: s.name.first?.isUppercase == true)
        case .named: .rgb(RGBStyle())
        }
    }

    /// A short label for the notation: "HEX", "RGB", "HSL", "HWB" or "NAME".
    public var label: String {
        switch self {
        case .hex: "HEX"
        case .rgb: "RGB"
        case .hsl: "HSL"
        case .hwb: "HWB"
        case .named: "NAME"
        }
    }
}
