//
//  CSSColorLiteral.swift
//  TextOps
//
//  One colour literal found in a text: where, which colour, and how it was written.
//
//  Created by David Sherlock on 12/9/26.
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// One colour literal found by ``CSSColorScanner``: its UTF-16 range in the scanned text, the
/// colour, and the notation to write an edit back in.
public struct CSSColorLiteral: Equatable, Sendable {
    public var range: NSRange
    public var color: CSSColor
    public var notation: CSSColorNotation

    public init(range: NSRange, color: CSSColor, notation: CSSColorNotation) {
        self.range = range
        self.color = color
        self.notation = notation
    }
}
