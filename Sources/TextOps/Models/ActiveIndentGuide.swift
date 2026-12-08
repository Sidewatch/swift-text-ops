//
//  ActiveIndentGuide.swift
//  TextOps
//
//  The one indent guide that marks the block the caret is in.
//
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// The guide of the block the caret is in (``IndentGuides/active(at:in:index:width:limit:)``): which
/// guide it is, counted from 0 at the left, and the 1-based lines it is drawn on.
public struct ActiveIndentGuide: Equatable, Sendable {
    /// The guide, 0 for the leftmost: it stands at column `level` × the indent width.
    public let level: Int
    /// The 1-based lines of its block.
    public let lines: ClosedRange<Int>

    /// The guide `level` over `lines`.
    public init(level: Int, lines: ClosedRange<Int>) {
        self.level = level
        self.lines = lines
    }
}
