// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ContactUiStateTests {
    private let english = Locale(identifier: "en_US")
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func summary(hasPhoto: Bool = true, template: String? = "Basic contact", lastInTouch: Date? = nil) -> ContactSummary {
        ContactSummary(
            id: "chandlerbing", name: "Chandler Bing", hasPhoto: hasPhoto, isFavourite: true, isPartial: false,
            isArchived: false, isMe: false, age: 58, templateName: template, lastInTouch: lastInTouch, updatedAt: nil
        )
    }

    private func field(_ type: String, raw: String) -> TemplateField {
        TemplateField(id: raw, label: type, type: type, isHidden: false, value: raw, rawValue: raw, file: nil, rows: nil)
    }

    private func page(_ id: String, filled: Int) -> TemplatePage {
        let fields = (0 ..< filled).map { TemplateField(
            id: "\(id)\($0)",
            label: "L",
            type: "text",
            isHidden: false,
            value: "v",
            rawValue: nil,
            file: nil,
            rows: nil
        ) }
        return TemplatePage(id: id, key: nil, label: id.capitalized, sections: [TemplateSection(id: "s", title: "S", fields: fields)])
    }

    private func loadedState() -> ContactUiState {
        var state = ContactUiState(vaultID: "personal")
        state.contact = .loaded(summary(), staleSince: nil)
        state.photoBase = "https://monica.test"
        return state
    }

    // MARK: Header

    @Test func `the face carries the photo's address only from the instance's answer`() {
        var state = loadedState()

        #expect(state.face?.avatarURL?.absoluteString == "https://monica.test/api/v1/vaults/personal/contacts/chandlerbing/avatar")
        #expect(state.faceAddresses.count == 1)

        state.contact = .loaded(summary(), staleSince: now)
        #expect(state.face?.avatarURL == nil)
        #expect(state.faceAddresses.isEmpty)

        state.contact = .loaded(summary(hasPhoto: false), staleSince: nil)
        #expect(state.face?.avatarURL == nil)

        state.contact = .loading
        #expect(state.face == nil)
    }

    @Test func `facts say last in touch and template, reminders only once known`() {
        var state = loadedState()
        state.contact = .loaded(summary(lastInTouch: nil), staleSince: nil)

        #expect(state.facts(now: now, locale: english) == [
            Fact(kind: .lastInTouch, value: "never"), Fact(kind: .template, value: "Basic contact"),
        ])

        state.reminders = .loaded(ContactReminders(dates: [
            ReminderDate(id: "o", name: "Call", day: Day(year: 2026, month: 12, day: 1), category: .overdue, repeat: nil),
            ReminderDate(id: "u", name: "Birthday", day: Day(year: 2026, month: 12, day: 9), category: .upcoming, repeat: nil),
        ]), staleSince: nil)
        #expect(state.facts(now: now, locale: english).map(\.value) == ["never", "1 awaiting an answer", "Basic contact"])

        state.reminders = .loaded(ContactReminders(dates: []), staleSince: nil)
        #expect(state.facts(now: now, locale: english)[1].value == "none waiting")
    }

    @Test func `no template, no template fact; no contact, no fact`() {
        var state = loadedState()
        state.contact = .loaded(summary(template: nil), staleSince: nil)

        #expect(state.facts(now: now, locale: english).map(\.kind) == [.lastInTouch])
        #expect(ContactUiState().facts(now: now, locale: english).isEmpty)
    }

    @Test func `the page is as old as its oldest part shown from the copy`() {
        var state = loadedState()
        #expect(state.staleSince == nil)

        state.pages = .loaded(ContactPages(pages: []), staleSince: now.addingTimeInterval(-60))
        state.timeline = .loaded(ContactTimeline(events: [], total: 0), staleSince: now.addingTimeInterval(-3600))
        state.groups = .failed(.unreachable)

        #expect(state.staleSince == now.addingTimeInterval(-3600))
    }

    // MARK: Related people

    private func related(_ id: String, hasPhoto: Bool, isPartial: Bool = false) -> Related {
        Related(id: id, name: id.capitalized, isPartial: isPartial, role: "friend", hasPhoto: hasPhoto)
    }

    private func relation(_ other: Related) -> Relation {
        Relation(id: "r-\(other.id)", typeName: "Friend", behaviour: .none, status: .current, other: other, contactHoldsRoleA: true)
    }

    @Test func `a related person's face carries the photo's address only from the instance's answer, online`() {
        var state = loadedState()
        state.relationships = .loaded(ContactRelationships(relationships: [relation(related("monica", hasPhoto: true))]), staleSince: nil)

        #expect(state.face(of: related("monica", hasPhoto: true)).avatarURL?.absoluteString
            == "https://monica.test/api/v1/vaults/personal/contacts/monica/avatar")

        // A copy keeps no photo.
        state.relationships = .loaded(ContactRelationships(relationships: [relation(related("monica", hasPhoto: true))]), staleSince: now)
        #expect(state.face(of: related("monica", hasPhoto: true)).avatarURL == nil)
        #expect(state.relatedAddresses.isEmpty)

        // Offline or signed out: nowhere to ask.
        state.relationships = .loaded(ContactRelationships(relationships: [relation(related("monica", hasPhoto: true))]), staleSince: nil)
        state.photoBase = nil
        #expect(state.face(of: related("monica", hasPhoto: true)).avatarURL == nil)
    }

    @Test func `a related person without a photo, or a partial one, keeps their initials`() {
        let state = loadedState()

        #expect(state.face(of: related("joey", hasPhoto: false)).avatarURL == nil)
        #expect(state.face(of: related("jack", hasPhoto: true, isPartial: true)).avatarURL == nil)
        #expect(state.face(of: related("joey", hasPhoto: false)).name == "Joey")
    }

    @Test func `the photos of the people linked are listed once each`() {
        var state = loadedState()
        state.relationships = .loaded(ContactRelationships(relationships: [
            relation(related("monica", hasPhoto: true)),
            relation(related("monica", hasPhoto: true)),
            relation(related("joey", hasPhoto: false)),
            relation(related("ross", hasPhoto: true)),
        ]), staleSince: nil)

        #expect(state.relatedAddresses.map(\.absoluteString) == [
            "https://monica.test/api/v1/vaults/personal/contacts/monica/avatar",
            "https://monica.test/api/v1/vaults/personal/contacts/ross/avatar",
        ])
    }

    // MARK: Tabs

    @Test func `Overview comes first and is chosen at first`() {
        let state = ContactUiState()

        #expect(state.tabs.map(\.tab) == [.overview, .relationships])
        #expect(state.selectedTab == .overview)
    }

    @Test func `the tabs are Overview, the pages with their counts, then Relationships with its total`() {
        var state = loadedState()
        state.pages = .loaded(ContactPages(pages: [page("general", filled: 4), page("empty", filled: 0)]), staleSince: nil)
        state.relationships = .loaded(ContactRelationships(relationships: [
            Relation(
                id: "r", typeName: "Friend", behaviour: .none, status: .current,
                other: Related(id: "j", name: "Joey", isPartial: false, role: nil), contactHoldsRoleA: true
            ),
        ]), staleSince: nil)

        #expect(state.tabs == [
            TabItem(tab: .overview, label: nil, count: nil),
            TabItem(tab: .page("general"), label: "General", count: 4),
            TabItem(tab: .page("empty"), label: "Empty", count: nil),
            TabItem(tab: .relationships, label: nil, count: 1),
        ])
    }

    @Test func `a page chosen that is no longer there falls back to Overview`() {
        var state = loadedState()
        state.pages = .loaded(ContactPages(pages: [page("general", filled: 1)]), staleSince: nil)
        state.tab = .page("general")
        #expect(state.selectedTab == .page("general"))
        #expect(state.selectedPage?.id == "general")

        state.pages = .loaded(ContactPages(pages: [page("work", filled: 1)]), staleSince: nil)

        #expect(state.selectedTab == .overview)
        #expect(state.selectedPage == nil)
    }

    // MARK: Quick actions

    @Test func `quick actions offer call, message and mail when known, and the life event always, inactive`() {
        var state = loadedState()
        #expect(state.quickActions == [QuickAction(action: .event, url: nil)])

        state.pages = .loaded(ContactPages(pages: [TemplatePage(id: "p", key: nil, label: "P", sections: [
            TemplateSection(id: "s", title: "S", fields: [field("phone", raw: "+1 212 555 0100"), field("email", raw: "a@b.com")]),
        ])]), staleSince: nil)

        #expect(state.quickActions.map(\.action) == [.call, .message, .mail, .event])
        #expect(state.quickActions.map { $0.url?.absoluteString } == ["tel:+12125550100", "sms:+12125550100", "mailto:a@b.com", nil])
    }

    @Test func `a contact with an email only is offered mail and the life event`() {
        var state = loadedState()
        state.pages = .loaded(ContactPages(pages: [TemplatePage(id: "p", key: nil, label: "P", sections: [
            TemplateSection(id: "s", title: "S", fields: [field("email", raw: "a@b.com")]),
        ])]), staleSince: nil)

        #expect(state.quickActions.map(\.action) == [.mail, .event])
    }

    // MARK: Part state

    @Test func `a part state gives its value and date only when loaded`() {
        #expect(PartState<Int>.loaded(1, staleSince: now).value == 1)
        #expect(PartState<Int>.loaded(1, staleSince: now).staleSince == now)
        #expect(PartState<Int>.loaded(1, staleSince: now).isFresh == false)
        #expect(PartState<Int>.loaded(1, staleSince: nil).isFresh)
        #expect(PartState<Int>.failed(.unreachable).value == nil)
        #expect(PartState<Int>.unavailable.staleSince == nil)
    }

    // MARK: Empty page (specs/010-contact-page-fields, Story 7)

    @Test func `a page with no field gives no block, one with empty fields still lists them`() {
        let none = TemplatePage(id: "w", key: nil, label: "Work", sections: [TemplateSection(id: "s", title: "", fields: [])])
        let empty = TemplatePage(id: "g", key: nil, label: "General", sections: [TemplateSection(id: "s", title: "S", fields: [
            TemplateField(id: "f", label: "Job", type: "text", isHidden: false, value: nil, rawValue: nil, file: nil, rows: nil),
        ])])

        #expect(none.sections.flatMap(\.blocks).isEmpty)
        #expect(empty.sections.flatMap(\.blocks).count == 1)
        #expect(empty.sections.first?.fields.first?.display == .notRecorded)
    }
}
