// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// What the fields of a template page need besides themselves: the images loaded, the file being
/// opened, and what a tap asks. Passed down unchanged, rows included.
struct FieldContext {
    /// Photos and images loaded so far, by address.
    var images: [URL: Data] = [:]
    /// The file on its way to the preview, to show it is coming.
    var openingFile: TemplateFile?
    var onOpenLink: (URL) -> Void = { _ in }
    var onOpenContact: (String) -> Void = { _ in }
    var onOpenImage: (URL) -> Void = { _ in }
    var onOpenFile: (TemplateFile) -> Void = { _ in }
}

/// One row of a card: the field's label above what it holds, drawn as its type asks (`display`).
/// Stateless. See `specs/010-contact-page-fields/contracts/ui.md`.
struct FieldView: View {
    let field: TemplateField
    let isFirst: Bool
    let context: FieldContext

    @Environment(\.locale) private var locale

    var body: some View {
        switch field.display {
        case .layout:
            EmptyView()
        case let .link(text, url, action):
            CardRow(isFirst: isFirst) {
                Button { context.onOpenLink(url) } label: {
                    LabelAbove(label: field.rowLabel(locale: locale)) {
                        Text(verbatim: text)
                            .foregroundStyle(Color.action)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityRemoveTraits(.isButton)
                .accessibilityAddTraits(.isLink)
                .accessibilityHint(Text(action.hint))
            }
        case let .address(lines, url):
            CardRow(isFirst: isFirst) {
                if let url {
                    Button { context.onOpenLink(url) } label: {
                        LabelAbove(label: field.rowLabel(locale: locale)) { addressLines(lines, colour: .action) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityRemoveTraits(.isButton)
                    .accessibilityAddTraits(.isLink)
                    .accessibilityHint(Text(LinkAction.directions.hint))
                } else {
                    LabelAbove(label: field.rowLabel(locale: locale)) { addressLines(lines, colour: .ink) }
                }
            }
        case let .relation(record, opens):
            CardRow(isFirst: isFirst) {
                RelationRowView(label: field.label, record: record, opensContactID: opens, onOpen: context.onOpenContact)
            }
        case let .file(file):
            CardRow(isFirst: isFirst) {
                FileRowView(label: field.label, file: file, isOpening: context.openingFile == file, onOpen: context.onOpenFile)
            }
        case .image:
            CardRow(isFirst: isFirst) {
                ImagesRowView(fields: [field], images: context.images, onOpen: context.onOpenImage)
            }
        case let .avatar(file):
            CardRow(isFirst: isFirst) {
                LabelAbove(label: field.label) {
                    FaceView(face: Face(id: field.id, name: ""), photo: file.content.flatMap { context.images[$0] }, size: 44, maxSize: 64)
                }
            }
        case let .rows(rows):
            CardRow(isFirst: isFirst) {
                RepeaterView(label: field.label, rows: rows, context: context)
            }
        case .hidden, .notRecorded, .text, .choices:
            CardRow(isFirst: isFirst) {
                LabelAbove(label: field.rowLabel(locale: locale)) {
                    SimpleValueView(display: field.display)
                }
            }
        }
    }

    private func addressLines(_ lines: [String], colour: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line)
            }
        }
        .foregroundStyle(colour)
    }
}

/// What a plain field holds: its text with a date's reminder bell, its choices as pills, "Not
/// recorded", or the hidden mark. Stateless.
struct SimpleValueView: View {
    let display: FieldDisplay
    /// Smaller text inside a repeating field's box.
    var compact = false

    var body: some View {
        switch display {
        case .hidden:
            Label {
                Text("contact_hidden")
            } icon: {
                Image(systemName: "eye.slash")
            }
            .foregroundStyle(Color.groupedMuted)
            .accessibilityLabel(Text("contact_hidden_value"))
        case let .text(text, reminder):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: text)
                    .foregroundStyle(Color.ink)
                if let reminder {
                    Image(systemName: "bell.fill")
                        .font(.footnote)
                        .foregroundStyle(Color.reminderBell)
                        .accessibilityLabel(Text("contact_field_reminder \(reminder)"))
                }
            }
        case let .choices(choices):
            FlowLayout(spacing: 6) {
                ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                    Text(verbatim: choice)
                        .font(compact ? .footnote : .subheadline)
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .frame(minHeight: 30)
                        .background(Color(.quaternarySystemFill), in: Capsule())
                }
            }
            .padding(.top, 3)
        default:
            Text("contact_not_recorded")
                .foregroundStyle(Color.groupedMuted)
        }
    }
}

/// A field's label in small grey above what it holds, read as one element "label, value".
struct LabelAbove<Value: View>: View {
    let label: String
    @ViewBuilder let value: () -> Value

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: label)
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
            value()
                .font(.body)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// One row of a card: its padding and the thin line above every row but the first.
struct CardRow<Content: View>: View {
    let isFirst: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
            .padding(.trailing, 16)
            .overlay(alignment: .top) {
                if !isFirst {
                    Rectangle().fill(Color.hairline).frame(height: 0.5)
                }
            }
            .padding(.leading, 16)
            // Its own height, always: a stack sharing out the page's height never squeezes a row.
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension LinkAction {
    /// What VoiceOver says a tap does.
    var hint: LocalizedStringResource {
        switch self {
        case .call: "contact_hint_call"
        case .mail: "contact_hint_mail"
        case .web: "contact_hint_web"
        case .directions: "contact_hint_directions"
        }
    }
}

/// Places its views left to right, wrapping onto as many lines as needed: a multiple choice's
/// pills. Nothing is ever cut.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var top = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var left = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(
                    at: CGPoint(x: left, y: top),
                    proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
                )
                left += min(size.width, bounds.width) + spacing
            }
            top += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let itemWidth = min(size.width, width)
            if !row.indices.isEmpty, row.width + spacing + itemWidth > width {
                rows.append(row)
                row = Row()
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + itemWidth
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty {
            rows.append(row)
        }
        return rows
    }
}
