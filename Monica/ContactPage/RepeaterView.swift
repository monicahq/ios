// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A repeating field: its label, then each row as a light box, titled by its first value, with the
/// other values in two columns (one at accessibility text sizes).
struct RepeaterView: View {
    let label: String
    let rows: [FieldRow]
    let context: FieldContext

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: label)
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .accessibilityAddTraits(.isHeader)
            ForEach(rows) { row in
                box(row)
            }
        }
    }

    private func box(_ row: FieldRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = row.title {
                Text(verbatim: title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .topLeading), count: columns),
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(row.otherFields.filter { !Self.isWide($0) }) { field in
                    subfield(field)
                }
            }
            ForEach(row.otherFields.filter(Self.isWide)) { field in
                FieldView(field: field, isFirst: true, context: context)
                    .padding(.horizontal, -16)
                    .padding(.vertical, -10)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func subfield(_ field: TemplateField) -> some View {
        switch field.display {
        case let .link(text, url, action):
            Button { context.onOpenLink(url) } label: {
                compactLabel(field) { Text(verbatim: text).foregroundStyle(Color.action) }
            }
            .buttonStyle(.plain)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityAddTraits(.isLink)
            .accessibilityHint(Text(action.hint))
        case let .address(lines, url):
            if let url {
                Button { context.onOpenLink(url) } label: {
                    compactLabel(field) { Text(verbatim: lines.joined(separator: "\n")).foregroundStyle(Color.action) }
                }
                .buttonStyle(.plain)
                .accessibilityRemoveTraits(.isButton)
                .accessibilityAddTraits(.isLink)
                .accessibilityHint(Text(LinkAction.directions.hint))
            } else {
                compactLabel(field) { Text(verbatim: lines.joined(separator: "\n")).foregroundStyle(Color.ink) }
            }
        default:
            compactLabel(field) { SimpleValueView(display: field.display, compact: true) }
        }
    }

    private func compactLabel(_ field: TemplateField, @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: field.rowLabel(locale: locale))
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
            value()
                .font(.subheadline)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// A relation, a file, an image or a nested repeating field takes the box's whole width.
    private static func isWide(_ field: TemplateField) -> Bool {
        switch field.display {
        case .relation, .file, .image, .avatar, .rows: true
        default: false
        }
    }
}
