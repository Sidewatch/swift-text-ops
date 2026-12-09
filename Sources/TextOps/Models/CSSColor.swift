//
//  CSSColor.swift
//  TextOps
//
//  An sRGB colour with alpha, as a CSS colour literal names it.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// An sRGB colour with alpha, every component in 0...1: what a CSS literal (`#c62222`,
/// `rgb(198 34 34)`, `hsl(0, 70%, 45%)`, `tomato`) resolves to. Parse one with
/// ``CSSColorParser/parse(_:)``, write one back with ``CSSColorFormatter/format(_:as:)``.
public struct CSSColor: Equatable, Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    /// Components are clamped to 0...1.
    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = Self.unit(red)
        self.green = Self.unit(green)
        self.blue = Self.unit(blue)
        self.alpha = Self.unit(alpha)
    }

    /// From 8-bit channels (0...255) and an alpha in 0...1.
    public init(bytes r: Int, _ g: Int, _ b: Int, alpha: Double = 1) {
        self.init(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, alpha: alpha)
    }

    /// The channels as 8-bit values, rounded: what `#rrggbb` writes.
    public var bytes: (red: Int, green: Int, blue: Int) { (Self.byte(red), Self.byte(green), Self.byte(blue)) }

    /// The alpha as an 8-bit value, rounded: what the last pair of `#rrggbbaa` writes.
    public var alphaByte: Int { Self.byte(alpha) }

    /// Whether two colours write the same `#rrggbbaa`: the equality a picker uses to decide
    /// whether anything changed, blind to the last bits a round trip through HSV disturbs.
    public func sameBytes(as other: CSSColor) -> Bool {
        bytes == other.bytes && alphaByte == other.alphaByte
    }

    static func unit(_ v: Double) -> Double { v.isNaN ? 0 : min(max(v, 0), 1) }
    static func byte(_ v: Double) -> Int { Int((unit(v) * 255).rounded()) }
}
