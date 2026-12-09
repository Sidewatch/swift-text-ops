//
//  HSVColor.swift
//  TextOps
//
//  Hue, saturation and value: the coordinates of a colour picker's square and hue strip.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// A colour as a picker holds it: `hue` in degrees (0..<360), `saturation`, `value` and
/// `alpha` in 0...1. A picker keeps its own HSV rather than recomputing it from RGB, because
/// grey has no hue: dragging the square to its left edge and back must not lose the hue strip.
public struct HSVColor: Equatable, Sendable {
    public var hue: Double
    public var saturation: Double
    public var value: Double
    public var alpha: Double

    public init(hue: Double, saturation: Double, value: Double, alpha: Double = 1) {
        let h = hue.truncatingRemainder(dividingBy: 360)
        self.hue = h < 0 ? h + 360 : h
        self.saturation = CSSColor.unit(saturation)
        self.value = CSSColor.unit(value)
        self.alpha = CSSColor.unit(alpha)
    }

    /// The HSV of an sRGB colour; a grey takes hue 0 (pass `keepingHue` to keep a picker's).
    public init(_ c: CSSColor, keepingHue: Double? = nil) {
        let maxC = max(c.red, c.green, c.blue), minC = min(c.red, c.green, c.blue)
        let delta = maxC - minC
        var h = 0.0
        if delta > 0 {
            if maxC == c.red {
                h = 60 * ((c.green - c.blue) / delta).truncatingRemainder(dividingBy: 6)
            } else if maxC == c.green {
                h = 60 * ((c.blue - c.red) / delta + 2)
            } else {
                h = 60 * ((c.red - c.green) / delta + 4)
            }
        } else if let keepingHue {
            h = keepingHue
        }
        self.init(hue: h, saturation: maxC == 0 ? 0 : delta / maxC, value: maxC, alpha: c.alpha)
    }

    /// The sRGB colour.
    public var color: CSSColor {
        let c = value * saturation
        let hp = hue / 60
        let x = c * (1 - abs(hp.truncatingRemainder(dividingBy: 2) - 1))
        let (r, g, b): (Double, Double, Double) =
            switch Int(hp) {
            case 0: (c, x, 0)
            case 1: (x, c, 0)
            case 2: (0, c, x)
            case 3: (0, x, c)
            case 4: (x, 0, c)
            default: (c, 0, x)
            }
        let m = value - c
        return CSSColor(red: r + m, green: g + m, blue: b + m, alpha: alpha)
    }
}
