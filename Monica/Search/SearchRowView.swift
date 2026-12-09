// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One person the search found: face, name in bold where the words are, "Archived", the vault when
/// every vault is searched, and where the words were found. One VoiceOver element, the label of the
/// button that opens their page. Stateless. See `specs/008-contact-search/contracts/ui.md`, "A row".
struct SearchRowView: View {
    let person: PersonFound
    let words: [String]
    let showsVault: Bool

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            FaceView(face: Face(id: person.id, name: person.name), photo: nil, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                nameLine
                if showsVault, !person.vaultName.isEmpty {
                    Text(verbatim: person.vaultName)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
                if let matched = person.matched {
                    Text(highlighted(matchedLine(matched), words: words))
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 54)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: rowLabel(person, showsVault: showsVault, locale: locale)))
    }

    private var nameLine: some View {
        // Wraps under the name at large sizes rather than squeezing it.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                name
                if person.isArchived {
                    archived
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                name
                if person.isArchived {
                    archived
                }
            }
        }
    }

    private var name: some View {
        Text(highlighted(shownName(person.name, locale: locale), words: words))
            .font(.body)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Said in words, inside a border: never by colour alone.
    private var archived: some View {
        Text("search_archived")
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.groupedMuted)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(Color.groupedMuted, lineWidth: 1))
    }
}
