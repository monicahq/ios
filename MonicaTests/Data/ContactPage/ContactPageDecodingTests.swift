import Foundation
@testable import Monica
import Testing

/// The answers of a contact's page, read from samples shaped as `resources/docs/api` writes them.
struct ContactPageDecodingTests {
    private func decode<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }

    // MARK: contact

    @Test func `a contact reads its header and facts`() throws {
        let contact = FakeMonica.contactJSON(
            id: "pam", name: "Pam Beesly", favourite: true, age: 36, template: "Default contact",
            lastInteraction: 1_756_166_400, photo: true
        )
        let json = #"{"data":\#(contact)}"#

        let summary = try decode(ApiDocument<ContactSummaryResource>.self, json).data.summary

        #expect(summary == ContactSummary(
            id: "pam", name: "Pam Beesly", hasPhoto: true, isFavourite: true, isPartial: false, isArchived: false, isMe: false,
            age: 36, templateName: "Default contact", lastInTouch: Date(timeIntervalSince1970: 1_756_166_400),
            updatedAt: Date(timeIntervalSince1970: 1_796_000_000)
        ))
    }

    @Test func `a contact missing every optional attribute still reads`() throws {
        let summary = try decode(ApiDocument<ContactSummaryResource>.self, #"{"data":{"id":"x","attributes":{"name":"X"}}}"#).data.summary

        #expect(summary.hasPhoto == false)
        #expect(summary.isFavourite == false && summary.isPartial == false && summary.isArchived == false && summary.isMe == false)
        #expect(summary.age == nil && summary.templateName == nil && summary.lastInTouch == nil && summary.updatedAt == nil)
    }

    // MARK: pages

    private func pages() throws -> ContactPages {
        try decode(ApiDocument<ContactPagesResource>.self, #"{"data":\#(FakeMonica.chandler.pages)}"#).data.pages
    }

    @Test func `pages keep their sections and fields in order`() throws {
        let pages = try pages()

        #expect(pages.pages.map(\.label) == ["General", "Ways to connect"])
        #expect(pages.pages.first?.sections.map(\.title) == ["Basics"])
        #expect(pages.pages.first?.sections.first?.fields.map(\.label) == ["Nickname", "Birthday", "Job", "Notes"])
    }

    @Test func `a repeating field keeps its rows, their integer ids read as text`() throws {
        let phones = try #require(pages().pages.last?.sections.first?.fields.first)

        #expect(phones.type == "repeater")
        #expect(phones.rows?.map(\.id) == ["70", "71"])
        #expect(phones.rows?.first?.fields.first?.value == "+1 212 555 0100 (Mobile)")
    }

    @Test func `the raw value is kept for a phone, an email and a link only`() throws {
        let fields = try #require(pages().pages.last?.sections.first?.fields)

        #expect(fields[0].rows?.first?.fields.first?.rawValue == "+1 212 555 0100")
        #expect(fields[1].rawValue == "chandler@bing.com")
        #expect(fields[2].rawValue == nil)
        #expect(fields[3].rawValue == "https://bing.example")
        let nickname = #"{"id":"1","label":"Nickname","type":"text","value":"Pammy","input":{"value":"Pammy"}}"#
        #expect(try decode(TemplateFieldResource.self, nickname).field.rawValue == nil)
    }

    @Test func `a hidden field holds no value`() throws {
        let notes = try #require(pages().pages.first?.sections.first?.fields.last)

        #expect(notes.isHidden)
        #expect(notes.value == nil && notes.rawValue == nil && notes.fileName == nil && notes.rows == nil)
    }

    @Test func `an unknown field type is kept as its text`() throws {
        let json = #"{"id":7,"label":"Mood","type":"emoji_scale","is_hidden":false,"value":"Happy","file":{"name":"a.png"}}"#

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.id == "7")
        #expect(field.type == "emoji_scale")
        #expect(field.value == "Happy")
        #expect(field.fileName == "a.png")
    }

    @Test func `a page without sections reads as empty`() throws {
        let json = #"{"data":{"attributes":{"pages":[{"id":"p","label":"Empty"}]}}}"#

        let pages = try decode(ApiDocument<ContactPagesResource>.self, json).data.pages

        #expect(pages.pages.first?.sections == [])
    }

    // MARK: reminders

    private func reminders(today: Day = Day(year: 2026, month: 12, day: 2)) throws -> ContactReminders {
        let dates = try decode(ApiPage<ReminderDateResource>.self, page(FakeMonica.chandler.reminderDates))
        let reminders = try decode(ApiPage<ReminderResource>.self, page(FakeMonica.chandler.reminders))
        return contactReminders(dates: dates.items, reminders: reminders.items, today: today)
    }

    private func page(_ items: [String]) -> String {
        #"{"data":[\#(items.joined(separator: ","))],"meta":{"page":1,"total":\#(items.count)}}"#
    }

    @Test func `reminder dates answered or cancelled are left out`() throws {
        let reminders = try reminders()

        #expect(reminders.dates.map(\.id) == ["o1", "o2", "o3", "o4"])
        #expect(reminders.dates.map(\.category) == [.overdue, .upcoming, .upcoming, .upcoming])
    }

    @Test func `each date says how often its reminder comes back`() throws {
        let reminders = try reminders()

        #expect(reminders.dates.map(\.repeat) == [
            .init(cadence: .monthly, interval: 1), .init(cadence: .yearly, interval: 1),
            .init(cadence: .weekly, interval: 2), .init(cadence: .once, interval: 1),
        ])
    }

    @Test func `a date of an unknown reminder has no repeat`() throws {
        let date = FakeMonica.reminderDate("o", reminder: "gone", "Call", "2026-12-01", "overdue")
        let dates = try decode(ApiPage<ReminderDateResource>.self, page([date]))

        let reminders = contactReminders(dates: dates.items, reminders: [], today: Day(year: 2026, month: 12, day: 2))

        #expect(reminders.dates.first?.repeat == nil)
    }

    @Test func `a reminder of an unknown cadence has no repeat, and an interval of at least one`() throws {
        let unknown = try decode(ReminderResource.self, #"{"id":"r","attributes":{"cadence":"hourly","interval":2}}"#)
        let zero = try decode(ReminderResource.self, #"{"id":"r","attributes":{"cadence":"weekly","interval":0}}"#)

        #expect(unknown.repeat == nil)
        #expect(zero.repeat == .init(cadence: .weekly, interval: 1))
    }

    // MARK: relationships

    private func relationships() throws -> ContactRelationships {
        let links = try decode(ApiPage<RelationshipResource>.self, page(FakeMonica.chandler.relationships))
        let types = try decode(ApiPage<RelationshipTypeResource>.self, page(FakeMonica.relationshipTypes))
        return contactRelationships(contactID: "chandlerbing", relationships: links.items, types: types.items)
    }

    @Test func `each relationship gives the other person and the contact's side`() throws {
        let links = try relationships().relationships

        #expect(links.first?.other == Related(id: "helenabing", name: "Helena Bing", isPartial: false, role: "parent"))
        #expect(links.first?.contactHoldsRoleA == false)
        #expect(links[2].other.id == "ericabing")
        #expect(links[2].contactHoldsRoleA)
        #expect(links[1].other.isPartial)
    }

    @Test func `each relationship takes its type's behaviour and status`() throws {
        let links = try relationships().relationships

        #expect(links.map(\.behaviour) == [.parentage, .parentage, .parentage, .parentage, .romantic, .romantic, .none])
        #expect(links.map(\.status) == [.current, .current, .current, .current, .current, .ended, .current])
        #expect(links.map(\.typeName).last == "Friend")
    }

    @Test func `a relationship of an unknown type has no behaviour`() throws {
        let links = try decode(ApiPage<RelationshipResource>.self, page(FakeMonica.chandler.relationships))

        let relationships = contactRelationships(contactID: "chandlerbing", relationships: links.items, types: [])

        #expect(relationships.relationships.allSatisfy { $0.behaviour == .none })
    }

    // MARK: groups

    @Test func `memberships read their group, dates and whether they are current`() throws {
        let json = #"{"data":[\#(FakeMonica.chandler.groups.joined(separator: ","))]}"#

        let memberships = try decode(ApiList<MembershipResource>.self, json).items.map(\.membership)

        #expect(memberships.map(\.groupName) == ["Central Perk regulars", "Bing family", "Tulsa office"])
        #expect(memberships.first?.joinedOn == Day(year: 1994, month: 9, day: 22))
        #expect(memberships[1].joinedOn == nil)
        #expect(memberships.last?.leftOn == Day(year: 2003, month: 1, day: 15))
        #expect(memberships.map(\.isCurrent) == [true, true, false])
    }

    @Test func `a membership without is_current is current until it is left`() throws {
        let json = #"{"id":"m","attributes":{"group":{"name":"G"},"left_on":"2020-01-01"}}"#

        #expect(try decode(MembershipResource.self, json).membership.isCurrent == false)
    }

    // MARK: timeline

    @Test func `a life event leaves the contact out of the people who were there`() throws {
        let events = try decode(ApiPage<LifeEventResource>.self, page(FakeMonica.chandler.lifeEvents)).items

        let first = try #require(events.first).event(contactID: "chandlerbing")

        #expect(first == TimelineEvent(
            id: "e1", title: "The twins start kindergarten", day: Day(year: 2009, month: 9, day: 8), precision: .day,
            place: "An elementary school, Westchester", note: "Jack and Judy drove up to see them go in.",
            others: ["Jack Geller", "Erica Bing", "Monica Geller"]
        ))
        #expect(events[1].event(contactID: "chandlerbing").precision == .month)
        #expect(events[3].event(contactID: "chandlerbing").place == nil)
    }

    @Test func `a blank place or note reads as none`() throws {
        let json = FakeMonica.lifeEvent("e", "E", "2020-01-01", location: "  ", narrative: "")

        let event = try decode(LifeEventResource.self, json).event(contactID: "chandlerbing")

        #expect(event.place == nil && event.note == nil)
    }

    @Test func `a value given as a number reads as its text`() throws {
        #expect(try decode([FlexibleText].self, #"[12, "a", 1.5]"#).map(\.text) == ["12", "a", "1.5"])
    }
}
