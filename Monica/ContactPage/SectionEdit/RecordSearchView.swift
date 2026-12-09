// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The search of the person or the record a relation field points to, pushed in the sheet: what is
/// typed is searched a moment after the last key, and a tap on a result chooses it. Stateless but
/// for the words being typed.
struct RecordSearchView: View {
    let search: RecordSearch
    let actions: SectionEditActions

    @State private var query = ""
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if let failure = search.failure {
                VStack(alignment: .leading, spacing: 8) {
                    ErrorText(message: failureText(failure), withIcon: true)
                    Button { actions.onSearch(query) } label: { TappableText("section_edit_try_again") }
                        .buttonStyle(.borderless)
                }
            } else if !search.isLongEnough {
                Text("section_edit_search_hint")
                    .foregroundStyle(Color.groupedMuted)
            } else if search.isSearching, search.results.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if search.results.isEmpty {
                Text("section_edit_no_results")
                    .foregroundStyle(Color.groupedMuted)
            }
            ForEach(search.results, id: \.id) { record in
                Button { actions.onChoose(record) } label: {
                    RecordRow(record: record)
                }
                .buttonStyle(.plain)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("section_edit_search"))
        .task(id: query) {
            // Waits for a pause in the typing.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            actions.onSearch(query)
        }
        .onChange(of: search.isSearching) { _, isSearching in
            // The results change out of sight of the search field: said once they arrive.
            guard !isSearching else { return }
            let text = search.failure.map(failureText) ?? (search.results.isEmpty
                ? localizedText("section_edit_no_results", locale: locale)
                : String(localized: "section_edit_results \(search.results.count)", bundle: localizedBundle(for: locale), locale: locale))
            AccessibilityNotification.Announcement(text).post()
        }
        .navigationTitle(Text(verbatim: recordSearchTitle(search.target, locale: locale)))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A record found: the face of a contact or the icon of a record, its name and its kind.
private struct RecordRow: View {
    let record: RelatedRecord

    var body: some View {
        HStack(spacing: 10) {
            if record.kind == .contact {
                FaceView(face: Face(id: record.id, name: record.name), photo: nil, size: 36, maxSize: 48)
            } else {
                Image(systemName: "building.2")
                    .foregroundStyle(Color.ink)
                    .frame(width: 36, height: 36)
                    .background(Color.groupedPage, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: record.name)
                    .foregroundStyle(Color.ink)
                if let entityType = record.entityType, !entityType.isEmpty {
                    Text(verbatim: entityType)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
