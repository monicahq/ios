// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A section being edited: what each field becomes in the editor, what is sent and what is checked.
/// See `specs/016-contact-section-edit/data-model.md` and `research.md`, R2, R5, R6 and R11.
struct SectionDraftTests {
    private let english = Locale(identifier: "en_US")
    private let french = Locale(identifier: "fr_FR")

    private func draft(_ section: String, locale: Locale = Locale(identifier: "en_US")) throws -> SectionDraft {
        try SectionDraft(section: FakeMonica.joeySection(section), locale: locale)
    }

    private func value(_ draft: SectionDraft, _ id: String) -> FieldValue? {
        draft.editable(at: FieldPath(fieldID: id))?.value
    }

    private func item(_ draft: SectionDraft, _ id: String) -> DraftItem? {
        draft.items.first { $0.id == id }
    }

    // MARK: What each field becomes

    @Test func `the fields keep the template's order, layout and read-only fields in place`() throws {
        let basics = try draft("s-basics")
        let layout = try draft("s-layout")

        #expect(basics.items.map(\.id) == [
            "f-nickname", "f-job", "f-height", "f-commute", "f-actor", "f-gender", "f-contract", "f-hobbies", "f-notes",
            "f-avatar", "f-legacy",
        ])
        #expect(layout.items == [.heading(id: "f-heading", text: "Heading"), .help(id: "f-tip", text: "Nothing to change here.")])
    }

    @Test func `a hidden field, an avatar and a choice without offer show read only, each with its reason`() throws {
        let basics = try draft("s-basics")

        guard case let .readOnly(_, hidden) = item(basics, "f-notes"), case let .readOnly(_, avatar) = item(basics, "f-avatar"),
              case let .readOnly(_, legacy) = item(basics, "f-legacy")
        else {
            Issue.record("Expected three read-only fields")
            return
        }
        #expect(hidden == .hidden)
        #expect(avatar == .notHere)
        #expect(legacy == .onTheWeb)
    }

    @Test func `each simple field starts from its stored value`() throws {
        let basics = try draft("s-basics")

        #expect(value(basics, "f-nickname") == .text("Joe"))
        #expect(value(basics, "f-height") == .number("178"))
        #expect(value(basics, "f-commute") == .duration(hours: "1", minutes: "30"))
        #expect(value(basics, "f-actor") == .yesNo(true))
        #expect(value(basics, "f-gender") == .choice(1))
        #expect(value(basics, "f-contract") == .choice(nil))
        #expect(value(basics, "f-hobbies") == .choices(ChoiceSet(ids: [6, 9])))
    }

    @Test func `a number is written with the person's decimal separator`() throws {
        var section = try FakeMonica.joeySection("s-basics")
        let fields = section.fields.map { field in
            var field = field
            if field.id == "f-height" {
                field.input = FieldInput(value: .number(1.5))
            }
            return field
        }
        section = TemplateSection(id: section.id, title: section.title, fields: fields)

        #expect(SectionDraft(section: section, locale: french).editable(at: FieldPath(fieldID: "f-height"))?.value == .number("1,5"))
        #expect(SectionDraft(section: section, locale: english).editable(at: FieldPath(fieldID: "f-height"))?.value == .number("1.5"))
    }

    @Test func `ways to connect, dates and the rest start from their stored values`() throws {
        let connect = try draft("s-connect")
        let dates = try draft("s-dates")
        let more = try draft("s-more")

        #expect(value(connect, "f-phone") == .labelled("+1 212 555 0100", LabelChoice(labelID: 31)))
        #expect(value(connect, "f-email") == .text("joey@example.com"))
        #expect(value(connect, "f-site") == .text(""))
        guard case let .address(address) = value(connect, "f-home") else {
            Issue.record("Expected an address")
            return
        }
        #expect(address.street == "90 Bedford Street" && address.country == "US" && address.label.labelID == 41)
        var reminder = ReminderDraft()
        reminder.isOn = true
        #expect(value(dates, "f-birthday") == .date(DateDraft(
            day: Day(year: 1968, month: 1, day: 9),
            yearUnknown: true,
            reminder: reminder
        )))
        #expect(value(dates, "f-audition") == .date(DateDraft(day: nil, yearUnknown: false, reminder: ReminderDraft())))
        guard case let .relation(friend) = value(more, "f-friend") else {
            Issue.record("Expected a relation")
            return
        }
        #expect(friend?.id == "chandlerbing")
        #expect(value(more, "f-headshot") == .file(FileDraft(kept: TemplateFile(
            id: "file-1", name: "headshot.pdf", mimeType: "application/pdf", size: 1200,
            content: URL(string: "{api}/vaults/personal/contacts/chandlerbing/files/file-1/content")
        ))))
        guard case let .rows(rows) = value(more, "f-agents") else {
            Issue.record("Expected rows")
            return
        }
        #expect(rows.map(\.rowID) == ["70"])
        #expect(rows.first?.items.first?.editable?.value == .text("Estelle"))
    }

    @Test func `a section is editable when one field can change`() throws {
        #expect(try FakeMonica.joeySection("s-basics").isEditable)
        #expect(try !FakeMonica.joeySection("s-layout").isEditable)
        let hiddenOnly = TemplateSection(id: "s", title: "Secret", fields: [
            TemplateField(id: "f", label: "Notes", type: "textarea", isHidden: true, value: nil, rawValue: nil, file: nil, rows: nil),
        ])
        #expect(!hiddenOnly.isEditable)
    }

    // MARK: Changes

    @Test func `nothing changed sends nothing, and a change typed back is no change`() throws {
        var basics = try draft("s-basics")
        #expect(!basics.hasChanges)
        #expect(basics.changes().isEmpty)

        basics.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
        #expect(basics.hasChanges)
        basics.set(.text("Joe"), at: FieldPath(fieldID: "f-nickname"))

        #expect(!basics.hasChanges)
        #expect(basics.changes().isEmpty)
    }

    @Test func `only the fields that changed are sent, an emptied one as null`() throws {
        var basics = try draft("s-basics")
        basics.set(.text("Joseph"), at: FieldPath(fieldID: "f-nickname"))
        basics.set(.yesNo(nil), at: FieldPath(fieldID: "f-actor"))

        let changes = basics.changes()

        #expect(changes.fields == ["f-nickname": .string("Joseph"), "f-actor": .null])
        #expect(changes.labels.isEmpty && changes.reminders.isEmpty && !changes.needsMultipart)
    }

    @Test func `numbers, durations and choices are sent in the save's shape`() throws {
        var basics = try draft("s-basics", locale: french)
        basics.set(.number("180,5"), at: FieldPath(fieldID: "f-height"))
        basics.set(.duration(hours: "2", minutes: "5"), at: FieldPath(fieldID: "f-commute"))
        basics.set(.choice(2), at: FieldPath(fieldID: "f-gender"))
        basics.set(.choice(5), at: FieldPath(fieldID: "f-contract"))

        let changes = basics.changes()

        #expect(changes.fields == [
            "f-height": .number(180.5), "f-commute": .number(125), "f-gender": .number(2), "f-contract": .number(5),
        ])
    }

    @Test func `a multiple choice sends every id picked, and new wordings beside them`() throws {
        var basics = try draft("s-basics")
        let items = try #require(basics.editable(at: FieldPath(fieldID: "f-hobbies"))?.field.offer?.items)
        let set = ChoiceSet(ids: [6, 9]).toggling(7, in: items).adding("Pizza", in: items)
        basics.set(.choices(set), at: FieldPath(fieldID: "f-hobbies"))

        let changes = basics.changes()

        #expect(changes.fields["f-hobbies"] == .array([.number(6), .number(7), .number(9)]))
        #expect(changes.newChoices == ["f-hobbies": ["Pizza"]])
    }

    @Test func `a choice switched off can be unpicked, not picked again`() {
        let items = [OfferedItem(id: 6, label: "Food"), OfferedItem(id: 9, label: "Ballet", isActive: false)]

        let unpicked = ChoiceSet(ids: [6, 9]).toggling(9, in: items)

        #expect(unpicked.ids == [6])
        #expect(unpicked.toggling(9, in: items).ids == [6])
    }

    @Test func `a new wording naming an offered choice picks it, and the same wording is added once`() {
        let items = [OfferedItem(id: 6, label: "Food"), OfferedItem(id: 7, label: "Acting")]

        let set = ChoiceSet().adding(" acting ", in: items).adding("Pizza", in: items).adding("pizza", in: items).adding("  ", in: items)

        #expect(set.ids == [7])
        #expect(set.new == ["Pizza"])
        #expect(set.removingNew("Pizza").new.isEmpty)
    }

    @Test func `a label changed sends the label, and the wording only for the label taking one`() throws {
        var connect = try draft("s-connect")
        connect.set(.labelled("+1 212 555 0100", LabelChoice(labelID: 33, wording: " Agent ")), at: FieldPath(fieldID: "f-phone"))

        var changes = connect.changes()

        #expect(changes.labels == ["f-phone": 33])
        #expect(changes.labelWordings == ["f-phone": "Agent"])

        connect.set(.labelled("+1 212 555 0100", LabelChoice(labelID: 32, wording: "Agent")), at: FieldPath(fieldID: "f-phone"))
        changes = connect.changes()

        #expect(changes.labels == ["f-phone": 32])
        #expect(changes.labelWordings == ["f-phone": String?.none])
    }

    @Test func `an address changed is sent whole, with its label`() throws {
        var connect = try draft("s-connect")
        guard case var .address(address) = value(connect, "f-home") else {
            Issue.record("Expected an address")
            return
        }
        address.postalCode = "10012"
        address.country = "FR"
        connect.set(.address(address), at: FieldPath(fieldID: "f-home"))

        let changes = connect.changes()

        #expect(changes.fields["f-home"] == .object([
            "po_box": .string(""), "extended": .string("Apartment 19"), "street": .string("90 Bedford Street"),
            "city": .string("New York"), "region": .string("NY"), "postal_code": .string("10012"), "country": .string("FR"),
        ]))
        #expect(changes.labels == ["f-home": 41])
        #expect(AddressDraft().isEmpty)
    }
}
