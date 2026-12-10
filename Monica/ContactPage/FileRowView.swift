// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A file: a tile with its extension, its name, its kind and size. Opens in the iPhone's preview.
struct FileRowView: View {
    let label: String
    let file: TemplateFile
    let isOpening: Bool
    let onOpen: (TemplateFile) -> Void

    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption2) private var tileText: CGFloat = 9
    @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 36

    var body: some View {
        Button { onOpen(file) } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: label)
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                HStack(spacing: 12) {
                    tile
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: file.name)
                            .font(.body)
                            .foregroundStyle(Color.ink)
                        Text(verbatim: file.line(locale: locale))
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                    }
                    Spacer(minLength: 0)
                    if isOpening {
                        ProgressView()
                            .accessibilityLabel(Text("contact_opening_file \(file.name)"))
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.groupedMuted)
                            .accessibilityHidden(true)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("contact_hint_open_file"))
    }

    private var tile: some View {
        Group {
            if let text = file.tileText {
                Text(verbatim: text)
                    .font(.system(size: min(tileText, 15), weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(file.kind == .pdf || file.kind == .word ? Color.action : Color.ink)
                    .padding(.bottom, 6)
            } else {
                Image(systemName: "doc")
                    .font(.footnote)
                    .foregroundStyle(Color.ink)
                    .padding(.bottom, 10)
            }
        }
        .frame(width: min(tileWidth, 60), height: min(tileWidth, 60) * 44 / 36, alignment: .bottom)
        .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityHidden(true)
    }
}
