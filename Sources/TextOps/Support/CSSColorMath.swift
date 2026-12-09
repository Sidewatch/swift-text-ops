//
//  CSSColorMath.swift
//  TextOps
//
//  The conversions CSS Color 4 defines between sRGB, HSL and HWB, and hue units.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// The sample conversions of CSS Color Module Level 4 (§7.1 `hslToRgb`, §8.1 `hwbToRgb`, and
/// their inverses `rgbToHsl` / `rgbToHwb` from the same sections), in fractions of 1 except
/// hue, which is degrees.
enum CSSColorMath {
    /// Degrees in one of an angle unit: `deg`, `rad`, `grad`, `turn` (CSS Values 4 §7.1).
    static func degreesPer(_ unit: String) -> Double {
        switch unit {
        case "rad": 180 / .pi
        case "grad": 0.9
        case "turn": 360
        default: 1
        }
    }

    static func normalizedHue(_ h: Double) -> Double {
        let r = h.truncatingRemainder(dividingBy: 360)
        return r < 0 ? r + 360 : r
    }

    /// §7.1 hslToRgb. Saturation and lightness are clamped to 0...1 first.
    static func hsl(hue: Double, saturation: Double, lightness: Double, alpha: Double) -> CSSColor {
        let h = normalizedHue(hue)
        let s = CSSColor.unit(saturation), l = CSSColor.unit(lightness)
        func f(_ n: Double) -> Double {
            let k = (n + h / 30).truncatingRemainder(dividingBy: 12)
            let a = s * min(l, 1 - l)
            return l - a * max(-1, min(k - 3, 9 - k, 1))
        }
        return CSSColor(red: f(0), green: f(8), blue: f(4), alpha: alpha)
    }

    /// §8.1 hwbToRgb: whiteness plus blackness of 1 or more is a grey of w / (w + b).
    static func hwb(hue: Double, whiteness: Double, blackness: Double, alpha: Double) -> CSSColor {
        let w = CSSColor.unit(whiteness), b = CSSColor.unit(blackness)
        if w + b >= 1 {
            let grey = w / (w + b)
            return CSSColor(red: grey, green: grey, blue: grey, alpha: alpha)
        }
        let pure = hsl(hue: hue, saturation: 1, lightness: 0.5, alpha: alpha)
        func mix(_ c: Double) -> Double { c * (1 - w - b) + w }
        return CSSColor(red: mix(pure.red), green: mix(pure.green), blue: mix(pure.blue), alpha: alpha)
    }

    /// §7.1 rgbToHsl: hue in degrees (0 for a grey), saturation and lightness in 0...1.
    static func toHSL(_ c: CSSColor) -> (hue: Double, saturation: Double, lightness: Double) {
        let maxC = max(c.red, c.green, c.blue), minC = min(c.red, c.green, c.blue)
        let l = (minC + maxC) / 2
        let d = maxC - minC
        guard d > 0 else { return (0, 0, l) }
        let s = (l == 0 || l == 1) ? 0 : (maxC - l) / min(l, 1 - l)
        return (hue(c, max: maxC, delta: d), s, l)
    }

    /// §8.1 rgbToHwb: hue in degrees (0 for a grey), whiteness and blackness in 0...1.
    static func toHWB(_ c: CSSColor) -> (hue: Double, whiteness: Double, blackness: Double) {
        let maxC = max(c.red, c.green, c.blue), minC = min(c.red, c.green, c.blue)
        let d = maxC - minC
        return (d > 0 ? hue(c, max: maxC, delta: d) : 0, minC, 1 - maxC)
    }

    private static func hue(_ c: CSSColor, max maxC: Double, delta d: Double) -> Double {
        let h: Double
        if maxC == c.red {
            h = (c.green - c.blue) / d + (c.green < c.blue ? 6 : 0)
        } else if maxC == c.green {
            h = (c.blue - c.red) / d + 2
        } else {
            h = (c.red - c.green) / d + 4
        }
        return normalizedHue(h * 60)
    }
}
