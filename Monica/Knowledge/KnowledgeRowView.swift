// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One note or list of a folder: a symbol, the title, then "Note · Edited 2 days ago" or "List · Not
/// in the app yet". A list is drawn in the muted colour (which keeps its contrast) and says in words
/// that it does not open. One VoiceOver element. Stateless. See
/// `specs/020-knowledge-folders-notes/contracts/ui.md`.
struct KnowledgeRowView: View {
    let document: KnowledgeDocument
    let now: Date

    @Environment(\.locale) private var locale
    /// The symbol's column grows with the text, so a large symbol never covers the title.
    @ScaledMetric(relativeTo: .body) private var symbolWidth = 24

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: document.isNote ? "doc.text" : "list.bullet")
                .font(.body)
                .foregroundStyle(Color.groupedMuted)
                .frame(width: symbolWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.title)
                    .font(.body)
                    .foregroundStyle(document.isNote ? Color.ink : Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: line)
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if document.isNote {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: KnowledgeText.label(of: document, locale: locale)))
    }

    private var line: String {
        switch document {
        case let .note(_, _, editedAt): KnowledgeText.noteLine(editedAt: editedAt, now: now, locale: locale)
        case .list: KnowledgeText.listLine(locale: locale)
        }
    }
}

/// A folder's header: its symbol, its name and how many notes and lists it holds; a heading for
/// VoiceOver. Stateless.
struct KnowledgeFolderHeaderView: View {
    let folder: FolderContents

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            Image(systemName: "folder")
                .foregroundStyle(Color.groupedMuted)
                .accessibilityHidden(true)
            Text(verbatim: folder.name)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let count = KnowledgeText.count(of: folder, locale: locale) {
                Text(verbatim: count)
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: KnowledgeText.label(of: folder, locale: locale)))
        .accessibilityAddTraits(.isHeader)
    }
}
