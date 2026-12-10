# Swift Text Ops

Dependency-free line transforms for a text editor — sort, dedupe, clean, join/split, re-case, transpose. Every operation is a pure `[String] -> [String]` function with no state, no I/O, and no mutation of its input, so they compose freely and test in microseconds. A companion `TextLines` bridges whole documents in and out, preserving the line terminator and trailing newline it found.

## Features

- **Sorting** — `LineOps.sort(_:by:descending:caseInsensitive:)` over three keys: `.alphabetical`, `.numeric` (the first number appearing anywhere in the line), and `.length`
- **Stable** — lines that compare equal keep their original relative order, in ascending *and* descending directions
- **Sensible numeric sort** — reads signs and decimals, handles numbered lists (`"12. Widgets"` sorts as 12) and version-ish text (`"v2"` before `"v10"`); lines with no number keep their order and park at the end rather than drifting with the direction
- **Reverse & shuffle** — `shuffle(_:using:)` takes a generator, so a shuffle can be seeded and asserted on
- **Dedupe & clean** — `unique` (keeps the first occurrence, order preserved, optionally case-insensitive), `removeBlankLines`, `collapseBlankRuns` (runs of blanks down to one, paragraphs intact), `trimTrailingWhitespace` (leading indentation untouched)
- **Join & split** — join every line into one on any separator; split every line on a delimiter into its own line
- **Case** — lower, upper, title
- **Transpose** — rows to columns on any delimiter; ragged rows pad to rectangular, so it round-trips when applied twice
- **Round-trip safe** — `TextLines.transform(_:_:)` detects CRLF / CR / LF, hides the empty element a trailing newline produces so a sort can't drag it into the middle of the file, and restores both
- **Auto-close** — `AutoClose.decide(typed:in:at:allowQuotes:pairs:wraps:marks:)`: the bracket/quote decision an editor applies (pair, wrap, step over, pass through) and `deletesPair` for Backspace. Pairing at a caret (`pairs`) and wrapping a selection (`wraps`) are separate switches; a quote wraps a selection even where quotes never pair (prose), `marks` adds a language's own wrappers (`AutoClose.markdownMarks`: `*`, `_`, `~`), and a selection with no letter or digit is replaced, not wrapped; pure, every rule pinned by tests
- **Markdown formatting** — `MarkdownFormatting`: inline styles that toggle (`**`, `*`, `~~`, `` ` ``, from inside or around the selection, the word at the caret when there is none), block styles per line that toggle off when every line has them (headings 1–6 and Paragraph, bulleted / numbered / task lists, quote, fenced code), a link, `listContinuation` for the Return that continues or ends a list, `listIndent` / `listOutdent` for the Tab and Shift-Tab that move a whole item a level in or out by its parent's marker width, `listBackspace` (after a marker: a task's box; an empty item's marker and whole indent, so one press leaves a list at any depth; an item with text out a level, or its top-level marker gone), `listLineBreak` (Shift-Return inside an item), `renumberList(in:around:)` (numbered lists count in order again: a nested list from 1, a top-level one from its lowest number, an all-`1.` list left alone; Return, Tab, Shift-Tab and Backspace renumber by themselves), and `context(in:selection:)` for a bar that shows the caret's styles; every call returns one `Edit` (range, replacement, selection) for one undo step
- **Pipe tables** — `MarkdownFormatting.table(in:selection:)` reads the table at the caret as cells with its alignments; `table(.format, …)` lays it out aligned (colons kept, cells padded per column), `.insertRowAbove/Below`, `.insertColumnBefore/After`, `.deleteRow`, `.deleteColumn` edit it around the caret's cell; `insertTable(in:selection:columns:rows:)` starts one on its own paragraph with "Column 1" selected; `tables(in:)` lists every table in order and `table(_:settingCell:column:to:in:)` sets one cell of the nth — what a cell edited in a rendered preview writes back
- **`.editorconfig`** — `EditorConfig.settings(for:)` resolves `indent_style`, `indent_size`, `tab_width`, `trim_trailing_whitespace` and `insert_final_newline` for a file: walks up to `root = true`, nearest file wins, sections apply in order, globs read the way the reference cores read them (`*`, `**`, `/**/`, `?`, `[…]`, `{a,b}`), CRLF files included; every field is optional, so silence is never a default
- **Git line ↔ editor line** — `LineNumberMap(text:)`: git ends a line at `\n` only, while TextKit and `NSString.lineRange` also break on a lone `\r`, U+0085, U+2028 and U+2029, so a file holding one has every git line number below it off by one per unit; the map records the extra breaks once (20 MB of UTF-16 in about 20 ms, `memchr` sweeps over `getCharacters` chunks) and converts both ways in O(log n), 1-based, monotone, clamped past either end; `isIdentity` says when the two numberings agree
- **Editor engine** — the pure halves of a code editor's commands, each returning one `TextEdit` (range, replacement, selection) or ranges, every line break kind read the same way (LF, CRLF, a lone CR, NEL, LS, PS):
  - `LineStartIndex` — where every line starts, O(log n) lookups both ways, kept current through an edit by `splice(edited:delta:in:)` instead of a rescan (fuzzed against a rescan); `LineRemap` slides line-anchored marks through the edit
  - `LineEdits` — duplicate, move, delete, indent, unindent a line or block
  - `CommentToggle` — line comments (`line(in:selection:token:)`) and block comments that unwrap only exactly one comment
  - `TextSearch` — find (plain or regex, never a zero-width match), next / previous with wrapping, Replace with templates, and where the caret lands after Replace All
  - `MultiCaret` — merging carets, where they land, and what Backspace / Delete take at each (a whole emoji, flag or CRLF, never half)
  - `BracketMatch` (the bracket at the caret and its partner by nesting), `ReturnIndent` (what Return inserts), `IndentGuides` (the guides each line shows, unbroken through the blank lines of a block, and the one guide of the block the caret is in), `WrapIndent` (the column a soft-wrapped line's continuation rows start at: its own indentation, tabs to their stops, and in Markdown the column a list item's text starts at), `FoldPlan` (comment runs and unchanged stretches as `Fold`s), `TrailingWhitespace` (trim-on-save), `LineOps.dedent`, `String.lineFeedCount`
- **CSS colours** — `CSSColorParser` reads one literal by CSS Color 4's grammar (hex of 3, 4, 6 or 8 digits; `rgb()`/`rgba()` and `hsl()`/`hsla()` in the legacy comma form and the modern space-and-slash form, with `none`, percentages, angle units and clamping; `hwb()`; the 148 named colours and `transparent`); `CSSColorFormatter` writes a colour back in the literal's own notation (hex length and case, commas or spaces, `rgb` becoming `rgba` when it gains an alpha, the hue unit, a name only while it still names the colour); `CSSColorScanner` finds literals in a text with the context rules an editor needs (a bare `#hex` only where the host says so, names only in a declaration's value); `HSVColor` for a picker's square and strips
- **Zero dependencies** — Foundation only
- **Cross-platform** — iOS, macOS, tvOS, watchOS, visionOS

## Requirements

- macOS 14+ (Foundation only; other Apple platforms at SwiftPM's default minimums)
- Swift 6.2+ (Swift 6 language mode)

## Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/Sidewatch/swift-text-ops.git", from: "0.1.0")
]
```

## Usage

```swift
import TextOps

// Operate on lines directly.
LineOps.sort(["banana", "Apple", "cherry"], caseInsensitive: true)
// ["Apple", "banana", "cherry"]

LineOps.sort(["item 10", "item 9", "item 100"], by: .numeric)
// ["item 9", "item 10", "item 100"]

LineOps.unique(["b", "a", "b", "c", "a"])
// ["b", "a", "c"]        — first occurrence wins, order preserved

LineOps.collapseBlankRuns(["a", "", "", "", "b"])
// ["a", "", "b"]

LineOps.transpose(["a\tb\tc", "d\te\tf"])
// ["a\td", "b\te", "c\tf"]
```

Or transform a whole document — the terminator and trailing newline survive:

```swift
// CRLF in, CRLF out; the trailing newline stays at the end instead of sorting to the top.
TextLines.transform("b\r\na\r\n") { LineOps.sort($0) }
// "a\r\nb\r\n"

// Compose freely.
TextLines.transform(source) { lines in
    LineOps.sort(LineOps.unique(LineOps.trimTrailingWhitespace(lines)))
}
```

### CSS colours

```swift
let (color, notation) = CSSColorParser.parse("rgba(198, 34, 34, .5)")!
var edited = color
edited.alpha = 1
CSSColorFormatter.format(edited, as: notation)          // "rgba(198, 34, 34, 1)"
CSSColorFormatter.format(edited, as: notation.next)     // "hsl(0, 70.7%, 45.5%)"

let css = "a { color: tomato; border: 1px solid #00f }" as NSString
CSSColorScanner.literals(in: css, range: NSRange(location: 0, length: css.length), bareHex: true, namedColors: true)
// two literals: "tomato" and "#00f", with their ranges, colours and notations
```

### Markdown

```swift
// One undoable edit per call: the range to replace, the text, and where the selection lands.
let e = MarkdownFormatting.toggle(.bold, in: "make it bold", selection: NSRange(location: 8, length: 4))
// e.replacement == "**bold**", e.selection == (10, 4)

MarkdownFormatting.context(in: "## Title", selection: NSRange(location: 3, length: 0)).block   // .heading(2)

// The table at the caret, formatted; a column after the caret's; a new table.
MarkdownFormatting.table(.format, in: text, selection: caret)
MarkdownFormatting.table(.insertColumnAfter, in: text, selection: caret)   // nil outside a table
MarkdownFormatting.insertTable(in: text, selection: caret, columns: 3, rows: 2)
```

### Editor engine

```swift
let text = textView.string as NSString

// Line lookups, spliced through each edit instead of rescanned.
var index = LineStartIndex(scanning: text)
let line = index.line(containing: caret)                       // 1-based
index.splice(edited: storage.editedRange, delta: storage.changeInLength, in: text)

// Commands return one TextEdit; apply it as one undo step.
let edit = CommentToggle.line(in: text, selection: selection, token: "//")
textView.insertText(edit.replacement, replacementRange: edit.range)
textView.setSelectedRange(edit.selection)

// Find and replace.
let next = TextSearch.next("x*", from: caret, in: text, caseSensitive: false, regex: true)   // nil: no zero-width matches
let edits = TextSearch.replaceAll("(\\d+)px", with: "$1rem", in: text, caseSensitive: true, regex: true)

// Several carets.
let targets = MultiCaret.backspaceTargets(carets, in: text)    // a whole emoji or CRLF each

// Indent guides: a line's own levels, a blank line the ones the text around it carries through.
let run = IndentGuides.run(around: line, in: text, index: index, width: 4)   // run.levels guides on every line of run.lines
let stale = IndentGuides.linesToRedraw(afterEditing: 12...12, in: text, index: index, width: 4)   // the edit's lines and the blank runs beside them
let active = IndentGuides.active(at: caretLine, in: text, index: index, width: 4)   // active?.level, drawn brighter over active?.lines

// The gutter's empty last line follows a final break of ANY kind, a lone CR included.
if text.endsWithLineBreak { lineCount += 1 }

// Rank a picker's rows: best score first, ties in the order the rows were given.
let rows = FuzzyScorer.rank(files, query: FuzzyQuery("main swift"), order: .scoreThenInputOrder) { $0.scorerItem }
```

### Line numbers

```swift
// A diff hunk or blame row carries git's line number; the editor numbers lines the Unicode way.
let map = LineNumberMap(text: textStorage.string as NSString)
if map.isIdentity { /* the numbers agree, nothing to convert */ }
map.unicodeLine(forGitLine: 2)      // "a\u{2028}b\nc\nd": git's line 2 ("c") is the editor's line 3
map.gitLine(forUnicodeLine: 2)      // the editor's line 2 ("b") is still inside git's line 1
map.gitLineCount, map.unicodeLineCount, map.extraBreakCount
```

## For agents

Read `CONTRIBUTING.md` first: the folder layout and the PR rules. `swift test` is the whole
check, and a new test must fail before the change it covers. `AGENTS.md` carries a
module map (`CLAUDE.md` imports it).

## License

MIT — see [LICENSE](LICENSE).
