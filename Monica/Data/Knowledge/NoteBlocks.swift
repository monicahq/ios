// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// One block of a note's text, as the note screen draws it with `Text`: its inline styles (emphasis,
/// strong, code, strikethrough, web links) stay in its `AttributedString`. See
/// `specs/020-knowledge-folders-notes/data-model.md`, "NoteBlock".
enum NoteBlock: Equatable, Sendable {
    case heading(level: Int, text: AttributedString)
    case paragraph(AttributedString)
    /// `depth` is 1 for an item of a top-level list.
    case listItem(depth: Int, marker: ListMarker, text: AttributedString)
    /// `depth` is 1 for a quote that is not inside another.
    case quote(depth: Int, text: AttributedString)
    /// Code, or HTML written in the note, shown as the text it is.
    case code(String)
    case rule
    case tableRow(cells: [AttributedString], isHeader: Bool)
}

enum ListMarker: Equatable, Sendable {
    case bullet
    case number(Int)
    /// A task item, `- [ ]` or `- [x]`: its state is shown, not changed.
    case task(done: Bool)
}

/// A note's Markdown as blocks, with Foundation's own parser (research R6). Raw HTML stays text, an
/// image becomes its description and is never loaded, and a link is kept only to a web address.
/// Pure and tied to no actor: a long note is turned into blocks off the main actor.
func noteBlocks(from markdown: String) -> [NoteBlock] {
    guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
    let options = AttributedString.MarkdownParsingOptions(
        allowsExtendedAttributes: false, interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible
    )
    guard let parsed = try? AttributedString(markdown: markdown, options: options) else {
        return [.paragraph(AttributedString(markdown))]
    }
    var blocks: [NoteBlock] = []
    var row: TableRow?
    for (intent, range) in parsed.runs[\.presentationIntent] {
        let text = inlineText(parsed[range])
        let components = intent?.components ?? []
        if let innermost = components.first, isTableCell(innermost.kind),
           let rowComponent = components.first(where: { $0.kind == .tableHeaderRow || isTableRow($0.kind) })
        {
            if let current = row, current.id == rowComponent.identity {
                row?.cells.append(text)
            } else {
                if let current = row {
                    blocks.append(.tableRow(cells: current.cells, isHeader: current.isHeader))
                }
                row = TableRow(id: rowComponent.identity, isHeader: rowComponent.kind == .tableHeaderRow, cells: [text])
            }
            continue
        }
        if let current = row {
            blocks.append(.tableRow(cells: current.cells, isHeader: current.isHeader))
            row = nil
        }
        if let block = block(for: components, text: text) {
            blocks.append(block)
        }
    }
    if let current = row {
        blocks.append(.tableRow(cells: current.cells, isHeader: current.isHeader))
    }
    return blocks
}

/// A table row being gathered, cell after cell.
private struct TableRow {
    let id: Int
    let isHeader: Bool
    var cells: [AttributedString]
}

/// The block one run of the same presentation makes. A run with no block (HTML written as a block)
/// is shown as code, the text it is.
private func block(for components: [PresentationIntent.IntentType], text: AttributedString) -> NoteBlock? {
    let plain = String(text.characters)
    guard let innermost = components.first else {
        let html = plain.trimmingCharacters(in: .newlines)
        return html.isEmpty ? nil : .code(html)
    }
    switch innermost.kind {
    case let .header(level):
        return .heading(level: level, text: text)
    case .codeBlock:
        return .code(plain.hasSuffix("\n") ? String(plain.dropLast()) : plain)
    case .thematicBreak:
        return .rule
    default:
        break
    }
    let lists = components.filter { $0.kind == .orderedList || $0.kind == .unorderedList }
    if let item = components.first(where: { isListItem($0.kind) }), let list = lists.first {
        let ordinal = if case let .listItem(ordinal) = item.kind {
            ordinal
        } else {
            1
        }
        if let (done, rest) = task(in: text) {
            return .listItem(depth: lists.count, marker: .task(done: done), text: rest)
        }
        return .listItem(depth: lists.count, marker: list.kind == .orderedList ? .number(ordinal) : .bullet, text: text)
    }
    let quotes = components.count { $0.kind == .blockQuote }
    if quotes > 0 {
        return .quote(depth: quotes, text: text)
    }
    return .paragraph(text)
}

/// The text of a run without its block, with only web links and without any image address.
private func inlineText(_ slice: AttributedSubstring) -> AttributedString {
    var text = AttributedString(slice)
    text.presentationIntent = nil
    text.imageURL = nil
    for (link, range) in text.runs[\.link] {
        if let link, !["http", "https"].contains(link.scheme?.lowercased() ?? "") {
            text[range].link = nil
        }
    }
    return text
}

/// `[ ] ` or `[x] ` opening a list item: whether it is done, and the item's text without it.
private func task(in text: AttributedString) -> (Bool, AttributedString)? {
    let characters = String(text.characters.prefix(4))
    let done: Bool
    switch characters {
    case "[ ] ": done = false
    case "[x] ", "[X] ": done = true
    default: return nil
    }
    let start = text.index(text.startIndex, offsetByCharacters: 4)
    return (done, AttributedString(text[start...]))
}

private func isListItem(_ kind: PresentationIntent.Kind) -> Bool {
    if case .listItem = kind {
        true
    } else {
        false
    }
}

private func isTableRow(_ kind: PresentationIntent.Kind) -> Bool {
    if case .tableRow = kind {
        true
    } else {
        false
    }
}

private func isTableCell(_ kind: PresentationIntent.Kind) -> Bool {
    if case .tableCell = kind {
        true
    } else {
        false
    }
}
