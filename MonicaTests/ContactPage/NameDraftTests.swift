// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

@testable import Monica
import Testing

/// The name as typed on the edit screen, and what saving it sends. See
/// `specs/014-contact-edit/data-model.md`, NameDraft.
struct NameDraftTests {
    private let pam = ContactSummary(
        id: "pam", name: "Dr Pam Beesly", hasPhoto: false, isFavourite: false, isPartial: false, isArchived: false, isMe: false,
        age: nil, templateName: nil, lastInTouch: nil, updatedAt: nil,
        prefix: "Dr", firstName: "Pam", lastName: "Beesly", nickname: "Pammy", maidenName: nil
    )

    @Test func `the draft starts from what the contact holds`() {
        let draft = NameDraft(pam)

        #expect(draft[.prefix] == "Dr")
        #expect(draft[.firstName] == "Pam")
        #expect(draft[.middleName] == "")
        #expect(draft[.lastName] == "Beesly")
        #expect(draft[.nickname] == "Pammy")
        #expect(draft[.maidenName] == "")
        #expect(draft.nameOrder == nil)
    }

    @Test func `nothing changed sends nothing`() {
        let draft = NameDraft(pam)

        #expect(draft.changes(from: pam).isEmpty)
        #expect(!draft.hasChanges(from: pam))
    }

    @Test func `only the parts that changed are sent`() {
        var draft = NameDraft(pam)
        draft[.lastName] = "Halpert"
        draft[.maidenName] = "Beesly"

        #expect(draft.changes(from: pam) == ["last_name": "Halpert", "maiden_name": "Beesly"])
        #expect(draft.hasChanges(from: pam))
    }

    @Test func `a part emptied is sent as nothing, which clears it`() {
        var draft = NameDraft(pam)
        draft[.prefix] = "   "

        let cleared: [String: String?] = ["prefix": nil]
        #expect(draft.changes(from: pam) == cleared)
    }

    @Test func `spaces around a part are not a change`() {
        var draft = NameDraft(pam)
        draft[.firstName] = " Pam "

        #expect(draft.changes(from: pam).isEmpty)
    }

    @Test func `the order of the name is sent when chosen, and nothing when reset to the reader's`() {
        var draft = NameDraft(pam)
        draft.nameOrder = .familyFirst
        #expect(draft.changes(from: pam) == ["name_order": "family_first"])

        var ordered = pam
        ordered.nameOrder = .familyFirst
        var reset = NameDraft(ordered)
        reset.nameOrder = nil
        let reader: [String: String?] = ["name_order": nil]
        #expect(reset.changes(from: ordered) == reader)
    }
}
