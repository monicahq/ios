import Foundation
@testable import Monica
import Testing

/// What the page derives from a template page's fields, without formatting a value.
struct ContactPagesTests {
    private func field(
        _ type: String = "text", value: String? = nil, raw: String? = nil, file: String? = nil,
        rows: [FieldRow]? = nil, hidden: Bool = false, id: String = "f"
    ) -> TemplateField {
        TemplateField(id: id, label: "Label", type: type, isHidden: hidden, value: value, rawValue: raw, fileName: file, rows: rows)
    }

    // MARK: Filled and shown

    @Test func `a field is filled by a value, a file or a row`() {
        #expect(field(value: "Chan").isFilled)
        #expect(field(file: "cv.pdf").isFilled)
        #expect(field(rows: [FieldRow(id: "1", fields: [])]).isFilled)
        #expect(field().isFilled == false)
        #expect(field(value: "", rows: []).isFilled == false)
    }

    @Test func `a field shows what it holds`() {
        #expect(field(value: "90 Bedford Street\nNew York").shown == .text("90 Bedford Street\nNew York"))
        #expect(field(file: "cv.pdf").shown == .file("cv.pdf"))
        #expect(field().shown == .notRecorded)
        #expect(field(value: "x", hidden: true).shown == .hidden)
        let rows = [FieldRow(id: "1", fields: [field(value: "a")])]
        #expect(field("repeater", rows: rows).shown == .rows(rows))
    }

    @Test func `a field of a type the app does not know shows as text`() {
        #expect(field("emoji_scale", value: "Happy").shown == .text("Happy"))
        #expect(field("emoji_scale", value: "Happy").link == nil)
    }

    @Test func `a page counts its filled fields, a repeating field once`() {
        let rows = [FieldRow(id: "1", fields: [field(value: "a")]), FieldRow(id: "2", fields: [field(value: "b")])]
        let page = TemplatePage(id: "p", key: nil, label: "P", sections: [
            TemplateSection(id: "s1", title: "S1", fields: [field(value: "x"), field(), field("repeater", rows: rows)]),
            TemplateSection(id: "s2", title: "S2", fields: [field(file: "f")]),
        ])

        #expect(page.count == 3)
        #expect(TemplatePage(id: "p", key: nil, label: "P", sections: [TemplateSection(id: "s", title: "S", fields: [field()])])
            .count == nil)
    }

    // MARK: Links

    @Test func `a phone opens the phone, an email the mail, a web address the browser`() {
        #expect(field("phone", value: "+1 212 555 0100 (Mobile)", raw: "+1 212 555 0100").link?.absoluteString == "tel:+12125550100")
        #expect(field("email", value: "a@b.com", raw: "a@b.com").link?.absoluteString == "mailto:a@b.com")
        #expect(field("url", value: "x", raw: "https://bing.example").link?.absoluteString == "https://bing.example")
    }

    @Test func `no link for another scheme, a hidden field, or without the raw value`() {
        #expect(field("url", raw: "javascript:alert(1)").link == nil)
        #expect(field("url", raw: "ftp://bing.example").link == nil)
        #expect(field("phone", raw: "+1 212 555 0100", hidden: true).link == nil)
        #expect(field("phone", value: "+1 212 555 0100").link == nil)
        #expect(field("text", raw: "+1 212 555 0100").link == nil)
    }

    @Test func `addresses are encoded, and an empty value opens nothing`() {
        #expect(contactLink(.mail, to: "chandler bing@example.com")?.absoluteString == "mailto:chandler%20bing@example.com")
        #expect(contactLink(.message, to: " +44 20 7946 0958 ")?.absoluteString == "sms:+442079460958")
        #expect(contactLink(.call, to: "  ") == nil)
        #expect(contactLink(.call, to: "Mobile") == nil)
        #expect(contactLink(.event, to: "x") == nil)
    }

    // MARK: Reach

    private func pages(_ fields: [TemplateField]) -> ContactPages {
        ContactPages(pages: [TemplatePage(id: "p", key: nil, label: "P", sections: [TemplateSection(id: "s", title: "S", fields: fields)])])
    }

    @Test func `the contact is reached by the first readable phone and email, rows included`() {
        let reach = pages([
            field("phone", raw: "+1 000", hidden: true, id: "hidden"),
            field("repeater", rows: [
                FieldRow(id: "1", fields: [field("phone", raw: "+1 212 555 0100", id: "p1")]),
                FieldRow(id: "2", fields: [field("phone", raw: "+1 212 555 0199", id: "p2")]),
            ]),
            field("email", raw: "  ", id: "blank"),
            field("email", raw: "chandler@bing.com", id: "e1"),
            field("email", raw: "other@bing.com", id: "e2"),
        ]).reachableBy

        #expect(reach == Reach(phone: "+1 212 555 0100", email: "chandler@bing.com"))
    }

    @Test func `a contact without phone nor email is reached by nothing`() {
        #expect(pages([field(value: "Chan")]).reachableBy == Reach())
        #expect(ContactPages(pages: []).reachableBy == Reach())
    }

    // MARK: Reminders

    private func date(_ id: String, _ category: AttentionEntry.Category) -> ReminderDate {
        ReminderDate(id: id, name: id, day: Day(year: 2026, month: 12, day: 1), category: category, repeat: nil)
    }

    @Test func `each filter shows its dates, All every one`() {
        let reminders = ContactReminders(dates: [date("o", .overdue), date("t", .today), date("u1", .upcoming), date("u2", .upcoming)])

        #expect(reminders.dates(in: .all).map(\.id) == ["o", "t", "u1", "u2"])
        #expect(reminders.dates(in: .overdue).map(\.id) == ["o"])
        #expect(reminders.dates(in: .today).map(\.id) == ["t"])
        #expect(reminders.dates(in: .upcoming).map(\.id) == ["u1", "u2"])
        #expect(reminders.awaitingCount == 2)
    }

    // MARK: Relationships

    private func relation(_ id: String, type: String, status: Relation.Status = .current) -> Relation {
        Relation(
            id: id, typeName: type, behaviour: .none, status: status,
            other: Related(id: id, name: id, isPartial: false, role: nil), contactHoldsRoleA: true
        )
    }

    @Test func `relationships are grouped by type, current ones first`() {
        let relationships = ContactRelationships(relationships: [
            relation("janice", type: "Partner", status: .ended),
            relation("joey", type: "Friend"),
            relation("monica", type: "Partner"),
        ])

        let types = relationships.byType

        #expect(types.map(\.typeName) == ["Partner", "Friend"])
        #expect(types.first?.relations.map(\.id) == ["monica", "janice"])
        #expect(relationships.total == 3)
    }
}
