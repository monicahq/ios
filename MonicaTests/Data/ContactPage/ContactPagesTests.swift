// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What the page derives from a template page's fields, without formatting a value.
struct ContactPagesTests {
    private func field(
        _ type: String = "text", value: String? = nil, raw: String? = nil, file: TemplateFile? = nil,
        rows: [FieldRow]? = nil, hidden: Bool = false, id: String = "f", label: String = "Label"
    ) -> TemplateField {
        TemplateField(id: id, label: label, type: type, isHidden: hidden, value: value, rawValue: raw, file: file, rows: rows)
    }

    private let pdf = TemplateFile(
        id: "lease", name: "lease.pdf", mimeType: "application/pdf", size: 245_760,
        content: URL(string: "https://monica.test/api/v1/vaults/v/contacts/c/files/lease/content")
    )

    // MARK: Filled and shown

    @Test func `a field is filled by a value, a file, a row, choices, an address or a record`() {
        #expect(field(value: "Chan").isFilled)
        #expect(field(file: pdf).isFilled)
        #expect(field(rows: [FieldRow(id: "1", fields: [])]).isFilled)
        var choices = field("multiselect")
        choices.choices = ["Jokes"]
        #expect(choices.isFilled)
        #expect(field().isFilled == false)
        #expect(field(value: "", rows: []).isFilled == false)
    }

    @Test func `a layout element is never filled nor drawn as a field`() {
        var divider = field("divider", value: "x")
        divider.storesValue = false
        #expect(divider.isLayout && divider.isFilled == false && divider.display == .layout)
        #expect(field("heading").display == .layout)
        #expect(field("help").isLayout)
    }

    @Test func `a field shows what it holds, "Not recorded" when nothing`() {
        #expect(field(value: "90 Bedford Street\nNew York").display == .text("90 Bedford Street\nNew York", reminder: nil))
        #expect(field("file", file: pdf).display == .file(pdf))
        #expect(field().display == .notRecorded)
        #expect(field("boolean").display == .notRecorded)
        #expect(field(value: "x", hidden: true).display == .hidden)
        let rows = [FieldRow(id: "1", fields: [field(value: "a")])]
        #expect(field("repeater", rows: rows).display == .rows(rows))
        #expect(field("repeater", rows: []).display == .notRecorded)
    }

    @Test(arguments: ["text", "textarea", "number", "select", "radio", "duration", "boolean"])
    func `a simple type shows its text as written`(type: String) {
        #expect(field(type, value: "Yes").display == .text("Yes", reminder: nil))
    }

    @Test func `a field of a type the app does not know shows as text`() {
        #expect(field("emoji_scale", value: "Happy").display == .text("Happy", reminder: nil))
        #expect(field("emoji_scale", value: "Happy").link == nil)
    }

    @Test func `without its details, a typed field falls back to its text`() {
        #expect(field("multiselect", value: "Jokes, Foosball").display == .text("Jokes, Foosball", reminder: nil))
        #expect(field("relation", value: "Monica Geller").display == .text("Monica Geller", reminder: nil))
        #expect(field("phone", value: "+1 212 (Mobile)").display == .text("+1 212 (Mobile)", reminder: nil))
        #expect(field("image", value: "a.png").display == .text("a.png", reminder: nil))
    }

    @Test func `a page counts its filled fields, a repeating field once, never a layout element`() {
        let rows = [FieldRow(id: "1", fields: [field(value: "a")]), FieldRow(id: "2", fields: [field(value: "b")])]
        var help = field("help", value: "Tap")
        help.storesValue = false
        let page = TemplatePage(id: "p", key: nil, label: "P", sections: [
            TemplateSection(id: "s1", title: "S1", fields: [field(value: "x"), field(), field("repeater", rows: rows), help]),
            TemplateSection(id: "s2", title: "S2", fields: [field("file", file: pdf)]),
        ])

        #expect(page.count == 3)
        #expect(TemplatePage(id: "p", key: nil, label: "P", sections: [TemplateSection(id: "s", title: "S", fields: [field()])])
            .count == nil)
    }

    // MARK: Story 1: dates and choices

    @Test func `a date followed by a reminder carries it, one without does not`() {
        var birthday = field("recurring_date", value: "08/04/1968")
        birthday.reminder = "Remind me every year"
        #expect(birthday.display == .text("08/04/1968", reminder: "Remind me every year"))
        var passport = field("date", value: "22/03/2029")
        passport.reminder = ""
        #expect(passport.display == .text("22/03/2029", reminder: nil))
        #expect(field("date").display == .notRecorded)
    }

    @Test func `a multiple choice shows each label picked, in order`() {
        var interests = field("multiselect", value: "Jokes, Foosball")
        interests.choices = ["Jokes", "Foosball"]
        #expect(interests.display == .choices(["Jokes", "Foosball"]))
    }

    // MARK: Story 2: links and addresses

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

    @Test func `a web address without a scheme opens as https`() {
        #expect(webLink("chandlerbing.example.com")?.absoluteString == "https://chandlerbing.example.com")
        #expect(webLink("not a site") == nil)
        #expect(webLink("localhost:8080") == nil)
    }

    @Test func `a link shows the value without its label, under its own label in lower case`() {
        var mobile = field("phone", value: "+1 212 555 0198 (Mobile)", raw: "+12125550198", label: "Phone")
        mobile.valueLabel = "Mobile"
        mobile.unlabelledValue = "+1 212 555 0198"
        let url = URL(string: "tel:+12125550198")

        #expect(mobile.display == url.map { .link("+1 212 555 0198", $0, .call) })
        #expect(mobile.rowLabel(locale: Locale(identifier: "en")) == "mobile")
        #expect(field("phone", label: "Phone").rowLabel(locale: Locale(identifier: "en")) == "Phone")
    }

    @Test func `without the label apart, a link shows the instance's text`() {
        let work = field("email", value: "c.bing@example.org", raw: "c.bing@example.org")
        let url = URL(string: "mailto:c.bing@example.org")
        #expect(work.display == url.map { .link("c.bing@example.org", $0, .mail) })
    }

    @Test func `a phone nothing can dial shows as text`() {
        #expect(field("phone", value: "ask Joey", raw: "ask Joey").display == .text("ask Joey", reminder: nil))
    }

    @Test func `an address shows its lines and opens directions to them`() {
        var home = field("address", value: "15 Yemen Road, New York")
        home.addressLines = ["15 Yemen Road", "New York, NY 10014"]

        guard case let .address(lines, url) = home.display else {
            Issue.record("not an address")
            return
        }
        #expect(lines == ["15 Yemen Road", "New York, NY 10014"])
        #expect(url?.absoluteString == "https://maps.apple.com/?daddr=15%20Yemen%20Road,%20New%20York,%20NY%2010014")
    }

    @Test func `an address without its lines is split on new lines, an empty one is not recorded`() {
        let old = field("address", value: "90 Bedford Street\nNew York, NY 10014")
        #expect(old.display == .address(
            ["90 Bedford Street", "New York, NY 10014"],
            directionsLink(to: ["90 Bedford Street", "New York, NY 10014"])
        ))
        #expect(field("address").display == .notRecorded)
        #expect(directionsLink(to: []) == nil)
    }

    // MARK: Story 3: relations

    private func related(_ kind: RelatedRecord.Kind, partial: Bool = false) -> RelatedRecord {
        RelatedRecord(
            kind: kind,
            id: "monicageller",
            name: "Monica Geller",
            initials: "MG",
            colour: nil,
            isPartial: partial,
            entityType: nil
        )
    }

    @Test func `a relation to a contact of the vault opens their page, anything else does not`() {
        var partner = field("relation")
        partner.record = related(.contact)
        #expect(partner.display == .relation(related(.contact), opensContactID: "monicageller"))
        partner.record = related(.contact, partial: true)
        #expect(partner.display == .relation(related(.contact, partial: true), opensContactID: nil))
        partner.record = related(.entity)
        #expect(partner.display == .relation(related(.entity), opensContactID: nil))
        partner.record = related(.other("possession"))
        #expect(partner.display == .relation(related(.other("possession")), opensContactID: nil))
    }

    // MARK: Story 6: files and images

    @Test func `a file, an image and an avatar show their file`() {
        #expect(field("file", file: pdf).display == .file(pdf))
        #expect(field("image", file: pdf).display == .image(pdf))
        #expect(field("avatar", file: pdf).display == .avatar(pdf))
        #expect(field("image", hidden: true).display == .hidden)
    }

    @Test func `a page lists its images in order, rows included, without the hidden nor those without an address`() throws {
        let first = try #require(URL(string: "https://monica.test/a"))
        let second = try #require(URL(string: "https://monica.test/b"))
        func image(_ id: String, _ address: URL?) -> TemplateFile {
            TemplateFile(id: id, name: "\(id).png", mimeType: "image/png", size: 1, content: address)
        }
        let page = TemplatePage(id: "p", key: nil, label: "P", sections: [TemplateSection(id: "s", title: "S", fields: [
            field("image", file: image("a", first), id: "i1", label: "Montauk"),
            field("image", hidden: true, id: "i2"),
            field("image", file: image("c", nil), id: "i3"),
            field(
                "repeater",
                rows: [FieldRow(id: "9", fields: [field("image", file: image("b", second), id: "i4", label: "Twins")])],
                id: "r"
            ),
        ])])

        #expect(page.images == [
            PageImage(id: "i1", caption: "Montauk", address: first),
            PageImage(id: "r/9/i4", caption: "Twins", address: second),
        ])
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
