// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The Relationships tab: every link of the contact, by type, current ones first, an ended one said
/// "Ended". A contact of the vault opens their page. Stateless.
struct RelationshipsView: View {
    let relationships: ContactRelationships
    /// The face of a person: with their photo's address when it can be asked.
    let face: (Related) -> Face
    /// The photos loaded so far, by address.
    let photos: [URL: Data]
    let onOpenContact: (String) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockHeading(title: "contact_tab_relationships", action: "contact_add", actionLabel: "contact_add_relationship")
            if relationships.relationships.isEmpty {
                EmptyBlockText(text: localizedText("contact_no_relationships", locale: locale))
            }
            ForEach(relationships.byType, id: \.typeName) { type in
                Text(verbatim: type.typeName)
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                ContactCard {
                    ForEach(Array(type.relations.enumerated()), id: \.element.id) { index, relation in
                        RelatedRowView(
                            person: relation.other,
                            face: face(relation.other),
                            photo: face(relation.other).avatarURL.flatMap { photos[$0] },
                            detail: detail(relation),
                            isFirst: index == 0,
                            onOpen: onOpenContact
                        )
                    }
                }
            }
        }
    }

    /// The role, and "Ended" for a link that ended.
    private func detail(_ relation: Relation) -> String? {
        let ended = relation.status == .ended ? localizedText("contact_ended", locale: locale) : nil
        let parts = [relation.other.role?.capitalized(with: locale), ended].compactMap(\.self).filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
