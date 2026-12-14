// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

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

        var expected = ContactSummary(
            id: "pam", name: "Pam Beesly", hasPhoto: true, isFavourite: true, isPartial: false, isArchived: false, isMe: false,
            age: 36, templateName: "Default contact", lastInTouch: Date(timeIntervalSince1970: 1_756_166_400),
            updatedAt: Date(timeIntervalSince1970: 1_796_000_000)
        )
        // What the edit screen changes (`specs/014-contact-edit/data-model.md`).
        expected.firstName = "Pam"
        expected.lastName = "Beesly"
        expected.structureVersionID = 41
        expected.nameRepresentations = summary.nameRepresentations
        #expect(summary == expected)
        #expect(summary.nameRepresentations?.map(\.givenName) == ["Pam"])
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

        #expect(pages.pages.map(\.label) == ["General", "Ways to connect", "Work"])
        #expect(pages.pages.first?.sections.map(\.title) == [
            "Identity",
            "Dates",
            "About",
            "People and records",
            "Health",
            "Files and photos",
        ])
        #expect(pages.pages.first?.sections.first?.fields.map(\.label).prefix(3) == ["Nickname", "Job title", "Gender"])
    }

    @Test func `a repeating field keeps its rows, their integer ids read as text`() throws {
        let phones = try #require(pages().pages[1].sections.first?.fields.first)

        #expect(phones.type == "repeater")
        #expect(phones.rows?.map(\.id) == ["70", "71"])
        #expect(phones.rows?.first?.fields.first?.value == "+1 212 555 0100 (Mobile)")
    }

    @Test func `the raw value is kept for a phone, an email and a link only`() throws {
        let fields = try #require(pages().pages[1].sections.first?.fields)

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
        #expect(notes.value == nil && notes.rawValue == nil && notes.file == nil && notes.rows == nil)
    }

    @Test func `an unknown field type is kept as its text`() throws {
        let json = #"{"id":7,"label":"Mood","type":"emoji_scale","is_hidden":false,"value":"Happy","file":{"id":"f","name":"a.png"}}"#

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.id == "7")
        #expect(field.type == "emoji_scale")
        #expect(field.value == "Happy")
        #expect(field.file?.name == "a.png")
    }

    // MARK: pages, details of #8129

    private let detailed = ##"""
    {"id":"12","label":"Phone","type":"phone","is_hidden":false,"stores_value":true,"help_text":"Work hours only",
     "value":"+1 212 555 0198 (Mobile)","input":{"value":"+12125550198","label_id":4,"label_wording":null},
     "choices":["Jokes","Foosball"],"address_lines":["15 Yemen Road","New York"],"reminder":"Remind me every year",
     "record":{"type":"contact","id":"monicageller","name":"Monica Geller","initials":"MG",
               "avatar_colour":"#a8447a","is_partial":false,"entity_type":null},
     "file":{"id":"e1c5","name":"lease.pdf","url":"https://example.test/files/e1c5","mime_type":"application/pdf","size":245760,
             "content":"https://example.test/api/v1/vaults/v/contacts/c/files/e1c5/content"},
     "rows":null,"value_label":"Mobile","unlabelled_value":"+1 212 555 0198"}
    """##

    @Test func `a field reads every detail the pages answer gives`() throws {
        let field = try decode(TemplateFieldResource.self, detailed).field

        #expect(field.storesValue == true)
        #expect(field.helpText == "Work hours only")
        #expect(field.choices == ["Jokes", "Foosball"])
        #expect(field.addressLines == ["15 Yemen Road", "New York"])
        #expect(field.reminder == "Remind me every year")
        #expect(field.record == RelatedRecord(
            kind: .contact, id: "monicageller", name: "Monica Geller", initials: "MG", colour: "#a8447a", isPartial: false, entityType: nil
        ))
        #expect(field.file == TemplateFile(
            id: "e1c5", name: "lease.pdf", mimeType: "application/pdf", size: 245_760,
            content: URL(string: "https://example.test/api/v1/vaults/v/contacts/c/files/e1c5/content")
        ))
        #expect(field.valueLabel == "Mobile")
        #expect(field.unlabelledValue == "+1 212 555 0198")
    }

    @Test func `a hidden field keeps none of the details`() throws {
        let json = detailed.replacingOccurrences(of: #""is_hidden":false"#, with: #""is_hidden":true"#)

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.choices == nil && field.addressLines == nil && field.reminder == nil && field.record == nil)
        #expect(field.file == nil && field.valueLabel == nil && field.unlabelledValue == nil && field.value == nil)
    }

    @Test func `the details are read in a repeating field's rows too`() throws {
        let json = #"{"id":"r","label":"Jobs","type":"repeater","rows":[{"id":3,"fields":[\#(detailed)]}]}"#

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.rows?.first?.fields.first?.choices == ["Jokes", "Foosball"])
    }

    @Test func `an answer of an instance before #8129 still reads, without details`() throws {
        let json = #"{"id":"1","label":"Phone","type":"phone","is_hidden":false,"value":"+1 (Mobile)","file":null,"rows":null}"#

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.value == "+1 (Mobile)")
        #expect(field.storesValue == nil && field.choices == nil && field.record == nil && field.file == nil)
    }

    @Test func `a record of a kind the app does not know is kept, an entity with its kind`() throws {
        let entity = #"{"id":"1","type":"relation","record":{"type":"entity","id":"a","name":"Ad agency","entity_type":"Organization"}}"#
        let other = #"{"id":"2","type":"relation","record":{"type":"possession","id":"b","name":"Bike"}}"#
        let empty = #"{"id":"3","type":"relation","record":{"type":"contact","id":"c","name":""}}"#

        #expect(try decode(TemplateFieldResource.self, entity).field.record?.entityType == "Organization")
        #expect(try decode(TemplateFieldResource.self, entity).field.record?.kind == .entity)
        #expect(try decode(TemplateFieldResource.self, other).field.record?.kind == .other("possession"))
        #expect(try decode(TemplateFieldResource.self, empty).field.record == nil)
    }

    @Test func `a layout element reads as holding no value`() throws {
        let json = #"{"id":"h","label":"","type":"help","stores_value":false,"help_text":"Tap a number to call."}"#

        let field = try decode(TemplateFieldResource.self, json).field

        #expect(field.storesValue == false)
        #expect(field.helpText == "Tap a number to call.")
    }

    @Test func `pages kept by the app before this version still read`() throws {
        // A 009 copy: `fileName` and none of the new keys.
        let kept = #"""
        {"pages":[{"id":"p","key":null,"label":"General","sections":[{"id":"s","title":"S","fields":[
          {"id":"f","label":"CV","type":"file","isHidden":false,"value":"cv.pdf","rawValue":null,"fileName":"cv.pdf","rows":null}
        ]}]}]}
        """#

        let pages = try decode(ContactPages.self, kept)

        let field = try #require(pages.pages.first?.sections.first?.fields.first)
        #expect(field.value == "cv.pdf")
        #expect(field.file == nil)
        #expect(field.display == .text("cv.pdf", reminder: nil))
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

    @Test func `a related person has a photo only when the instance says so, and never a partial one`() throws {
        let links = try relationships().relationships

        // Monica Geller has one; Helena and Nora (partial) come without the field: no photo.
        #expect(links.first { $0.other.id == "monicageller" }?.other.hasPhoto == true)
        #expect(links.first { $0.other.id == "helenabing" }?.other.hasPhoto == false)
        #expect(links.first { $0.other.id == "norabing" }?.other.hasPhoto == false)
    }

    @Test func `a person of a relationship answered without the photo fields has none`() throws {
        let side = try decode(RelationshipSide.self, #"{"id":"p","name":"Pam","is_partial":false,"role":"partner"}"#)
        let withPhoto = try decode(
            RelationshipSide.self, #"{"id":"p","name":"Pam","is_partial":true,"role":"partner","avatar":{"id":"f","url":"u"}}"#
        )

        #expect(side.avatar == nil)
        #expect(withPhoto.avatar != nil)
    }

    @Test func `a copy written before the photo was kept reads back without one`() throws {
        let old = try decode(Related.self, #"{"id":"p","name":"Pam","isPartial":false,"role":"partner"}"#)
        let kept = try JSONDecoder().decode(Related.self, from: JSONEncoder().encode(Related(id: "p", name: "Pam", isPartial: false, role: nil, hasPhoto: true)))

        #expect(old == Related(id: "p", name: "Pam", isPartial: false, role: "partner"))
        #expect(kept.hasPhoto)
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
