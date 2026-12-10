// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One block of a note's text, drawn natively: a heading at its level (a heading for VoiceOver too),
/// a paragraph, a list item, a quote, code, a rule or a table row. Text can be selected; a web link
/// opens in the browser through the environment's `openURL`. Stateless. See
/// `specs/020-knowledge-folders-notes/contracts/ui.md`, "Note screen".
struct NoteBlockView: View {
    let block: NoteBlock

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        switch block {
        case let .heading(level, text):
            Text(linked(text))
                .font(headingFont(level))
                .foregroundStyle(Color.ink)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHeading(headingLevel(level))
                .styledText()
        case let .paragraph(text):
            Text(linked(text))
                .font(.body)
                .foregroundStyle(Color.ink)
                .styledText()
        case let .listItem(depth, marker, text):
            listItem(depth: depth, marker: marker, text: text)
        case let .quote(depth, text):
            HStack(alignment: .top, spacing: 12) {
                ForEach(0 ..< depth, id: \.self) { _ in
                    Capsule()
                        .fill(Color.groupedMuted)
                        .frame(width: 3)
                }
                .accessibilityHidden(true)
                Text(linked(text))
                    .font(.body)
                    .foregroundStyle(Color.groupedMuted)
                    .styledText()
            }
            .fixedSize(horizontal: false, vertical: true)
        case let .code(code):
            codeBlock(code)
        case .rule:
            Divider()
                .padding(.vertical, 4)
                .accessibilityHidden(true)
        case let .tableRow(cells, isHeader):
            tableRow(cells, isHeader: isHeader)
        }
    }

    // MARK: Parts

    private func listItem(depth: Int, marker: ListMarker, text: AttributedString) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            switch marker {
            case .bullet:
                Text(verbatim: depth > 1 ? "◦" : "•")
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityHidden(true)
            case let .number(number):
                Text(verbatim: "\(number).")
                    .monospacedDigit()
                    .foregroundStyle(Color.groupedMuted)
            case let .task(done):
                Image(systemName: done ? "checkmark.square" : "square")
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityLabel(Text(verbatim: KnowledgeText.task(done: done, locale: locale)))
            }
            Text(linked(text))
                .font(.body)
                .foregroundStyle(Color.ink)
                .strikethrough(marker == .task(done: true), color: Color.groupedMuted)
                .styledText()
        }
        .padding(.leading, CGFloat(depth - 1) * 20)
        .combinedUnlessLinked(text)
    }

    private func codeBlock(_ code: String) -> some View {
        let text = Text(verbatim: code)
            .font(.callout.monospaced())
            .foregroundStyle(Color.ink)
            .textSelection(.enabled)
            .padding(12)
        // Sideways scrolling keeps code lines whole; at accessibility sizes, they wrap instead.
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                text.fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal) {
                    text.fixedSize()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.hairline.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
    }

    private func tableRow(_ cells: [AttributedString], isHeader: Bool) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return VStack(spacing: 0) {
            layout {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                    Text(linked(cell))
                        .font(isHeader ? .body.bold() : .body)
                        .foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .styledText()
                }
            }
            .padding(.vertical, 6)
            Divider()
                .accessibilityHidden(true)
        }
        .combinedUnlessLinked(cells.reduce(AttributedString(), +))
        .accessibilityAddTraits(isHeader ? .isHeader : [])
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .title2.bold()
        case 2: .title3.bold()
        default: .headline
        }
    }

    /// One level under the Markdown's: the note's title is the screen's first heading.
    private func headingLevel(_ level: Int) -> AccessibilityHeadingLevel {
        switch level {
        case 1: .h2
        case 2: .h3
        case 3: .h4
        case 4: .h5
        default: .h6
        }
    }
}

/// The text with its links underlined, so a link is told apart without its colour (WCAG 1.4.1).
private func linked(_ text: AttributedString) -> AttributedString {
    var text = text
    for (link, range) in text.runs[\.link] where link != nil {
        text[range].underlineStyle = .single
    }
    return text
}

private extension View {
    /// One VoiceOver element, unless the text holds a link: combined, a link could no longer be
    /// activated or found in the Links rotor.
    @ViewBuilder func combinedUnlessLinked(_ text: AttributedString) -> some View {
        if text.runs[\.link].contains(where: { $0.0 != nil }) {
            accessibilityElement(children: .contain)
        } else {
            accessibilityElement(children: .combine)
        }
    }

    /// Text that wraps rather than being cut, and that can be selected to copy.
    func styledText() -> some View {
        fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
    }
}
