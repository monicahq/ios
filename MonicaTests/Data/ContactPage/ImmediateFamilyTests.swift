// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

/// Parents, children and current partners, as the web's scopes find them.
struct ImmediateFamilyTests {
    private func relation(
        _ id: String, _ behaviour: Relation.Behaviour, holdsA: Bool, status: Relation.Status = .current, partial: Bool = false
    ) -> Relation {
        Relation(
            id: id, typeName: "T", behaviour: behaviour, status: status,
            other: Related(id: id, name: id.capitalized, isPartial: partial, role: nil), contactHoldsRoleA: holdsA
        )
    }

    @Test func `a parent holds the first role of a parentage type, a child the second`() {
        let family = ContactRelationships(relationships: [
            relation("helena", .parentage, holdsA: false),
            relation("erica", .parentage, holdsA: true),
            relation("nora", .parentage, holdsA: false, partial: true),
            relation("jack", .parentage, holdsA: true),
        ]).immediateFamily

        #expect(family.parents.map(\.id) == ["helena", "nora"])
        #expect(family.children.map(\.id) == ["erica", "jack"])
        #expect(family.parents.last?.isPartial == true)
    }

    @Test func `only current romantic links are partners`() {
        let family = ContactRelationships(relationships: [
            relation("janice", .romantic, holdsA: false, status: .ended),
            relation("monica", .romantic, holdsA: true),
        ]).immediateFamily

        #expect(family.partners.map(\.id) == ["monica"])
    }

    @Test func `other links are not family`() {
        let family = ContactRelationships(relationships: [relation("joey", .none, holdsA: true)]).immediateFamily

        #expect(family.isEmpty)
        #expect(ContactRelationships(relationships: []).immediateFamily.isEmpty)
    }
}
