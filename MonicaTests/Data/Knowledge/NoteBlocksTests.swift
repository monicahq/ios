// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A note's Markdown turned into the blocks the note screen draws (research R6).
struct NoteBlocksTests {
    /// A block with its texts as plain strings, to compare without the inline attributes.
    private enum Plain: Equatable {
        case heading(Int, String)
        case paragraph(String)
        case item(Int, ListMarker, String)
        case quote(Int, String)
        case code(String)
        case rule
        case row([String], Bool)
    }

    private func plain(_ markdown: String) -> [Plain] {
        noteBlocks(from: markdown).map { block in
            switch block {
            case let .heading(level, text): .heading(level, String(text.characters))
            case let .paragraph(text): .paragraph(String(text.characters))
            case let .listItem(depth, marker, text): .item(depth, marker, String(text.characters))
            case let .quote(depth, text): .quote(depth, String(text.characters))
            case let .code(code): .code(code)
            case .rule: .rule
            case let .tableRow(cells, isHeader): .row(cells.map { String($0.characters) }, isHeader)
            }
        }
    }

    private func links(_ markdown: String) -> [URL] {
        noteBlocks(from: markdown).flatMap { block -> [URL] in
            guard case let .paragraph(text) = block else { return [] }
            return text.runs.compactMap(\.link)
        }
    }

    @Test func `headings keep their level`() {
        #expect(plain("# One\n## Two\n### Three\n#### Four\n##### Five\n###### Six") == [
            .heading(1, "One"), .heading(2, "Two"), .heading(3, "Three"), .heading(4, "Four"), .heading(5, "Five"), .heading(6, "Six"),
        ])
    }

    @Test func `a paragraph keeps its inline styles`() throws {
        let blocks = noteBlocks(from: "Some *italic*, **bold**, `code` and ~~gone~~.")
        guard case let .paragraph(text) = try #require(blocks.first) else {
            Issue.record("Not a paragraph")
            return
        }

        #expect(String(text.characters) == "Some italic, bold, code and gone.")
        let intents = text.runs.compactMap(\.inlinePresentationIntent)
        #expect(intents.contains(.emphasized))
        #expect(intents.contains(.stronglyEmphasized))
        #expect(intents.contains(.code))
        #expect(intents.contains(.strikethrough))
        #expect(text.runs.allSatisfy { $0.presentationIntent == nil })
    }

    @Test func `lists keep their depth and their numbers`() {
        #expect(plain("- Living room\n  - North wall\n- Bedroom\n\n1. Sand\n2. Paint") == [
            .item(1, .bullet, "Living room"),
            .item(2, .bullet, "North wall"),
            .item(1, .bullet, "Bedroom"),
            .item(1, .number(1), "Sand"),
            .item(1, .number(2), "Paint"),
        ])
    }

    @Test func `tasks show their state, without their brackets`() {
        #expect(plain("- [ ] Buy brushes\n- [x] Pick the colour\n- [X] **Sand**") == [
            .item(1, .task(done: false), "Buy brushes"),
            .item(1, .task(done: true), "Pick the colour"),
            .item(1, .task(done: true), "Sand"),
        ])
    }

    @Test func `quotes, code, rules and tables`() {
        #expect(plain("> Outer\n>\n> > Inner\n\n```swift\nlet x = 1\n```\n\n---\n\n| Room | Colour |\n|---|---|\n| Kitchen | Blue |") == [
            .quote(1, "Outer"),
            .quote(2, "Inner"),
            .code("let x = 1"),
            .rule,
            .row(["Room", "Colour"], true),
            .row(["Kitchen", "Blue"], false),
        ])
    }

    @Test func `HTML written in a note stays text`() {
        #expect(plain("<b>Raw</b> <script>alert(1)</script>") == [.paragraph("<b>Raw</b> <script>alert(1)</script>")])
        #expect(plain("Before\n\n<div>\nhello\n</div>\n\nAfter") == [
            .paragraph("Before"),
            .code("<div>\nhello\n</div>"),
            .paragraph("After"),
        ])
    }

    @Test func `an image is its description, never its address`() {
        let blocks = noteBlocks(from: "![Swatch](https://example.com/swatch.png)")

        #expect(plain("![Swatch](https://example.com/swatch.png)") == [.paragraph("Swatch")])
        if case let .paragraph(text) = blocks.first {
            #expect(text.runs.allSatisfy { $0.imageURL == nil })
        }
    }

    @Test func `only web links are kept`() throws {
        let markdown = "[a](https://a.example) [b](http://b.example) [c](javascript:alert(1)) [d](file:///etc) [e](mailto:x@y.z) [f](tel:123)"

        #expect(try links(markdown) == [url("https://a.example"), url("http://b.example")])
        #expect(plain(markdown) == [.paragraph("a b c d e f")])
    }

    @Test func `soft breaks join lines, hard breaks keep them`() {
        #expect(plain("line one\nline two  \nhard break") == [.paragraph("line one line two\nhard break")])
    }

    @Test func `an empty or blank text has no block`() {
        #expect(noteBlocks(from: "").isEmpty)
        #expect(noteBlocks(from: "  \n\n ").isEmpty)
    }

    @Test func `a long note gives all its blocks`() {
        let blocks = noteBlocks(from: FakeMonica.Knowledge.longText)

        #expect(FakeMonica.Knowledge.longText.count > 50000)
        #expect(blocks.count == 1400)
        #expect(blocks.first == .heading(level: 2, text: AttributedString("Day 1")))
    }

    @Test func `the sample note gives every kind of block`() {
        let kinds = Set(plain(FakeMonica.Knowledge.everyBlock).map { block -> String in
            switch block {
            case .heading: "heading"
            case .paragraph: "paragraph"
            case let .item(_, marker, _): if case .task = marker {
                    "task"
                } else {
                    "item"
                }
            case .quote: "quote"
            case .code: "code"
            case .rule: "rule"
            case .row: "row"
            }
        })

        #expect(kinds == ["heading", "paragraph", "item", "task", "quote", "code", "rule", "row"])
    }
}
