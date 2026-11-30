//
//  IndentGuideRun.swift
//  TextOps
//
//  Lines that show the same indent guides: one line with text, or the blank lines between two.
//
//  Copyright © 2026 ArrayPress Limited. MIT licence.
//

import Foundation

/// A run of lines that show the same number of indent guides: one line with text, or blank lines
/// that take theirs from the text around them (``IndentGuides/run(around:in:index:width:)``).
public struct IndentGuideRun: Equatable, Sendable {
    /// The 1-based lines of the run.
    public let lines: ClosedRange<Int>
    /// How many guides each of them shows.
    public let levels: Int

    /// A run of `lines`, each showing `levels` guides.
    public init(lines: ClosedRange<Int>, levels: Int) {
        self.lines = lines
        self.levels = levels
    }
}
