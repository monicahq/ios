// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What a section being edited sends for dates, relations, files and rows. See
/// `specs/016-contact-section-edit/contracts/monica-api.md`, §2.
struct SectionDraftSendingTests {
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

    // MARK: Dates, relations, files and rows

    @Test func `a date sends its day and its unknown year; its reminder only when it changed`() throws {
        var dates = try draft("s-dates")
        guard case var .date(birthday) = value(dates, "f-birthday") else {
            Issue.record("Expected a date")
            return
        }
        birthday.day = Day(year: 1968, month: 1, day: 10)
        dates.set(.date(birthday), at: FieldPath(fieldID: "f-birthday"))

        var changes = dates.changes()

        #expect(changes.fields == ["f-birthday": .string("1968-01-10")])
        #expect(changes.yearIsUnknown == ["f-birthday": true])
        #expect(changes.reminders.isEmpty)

        birthday.reminder?.time = "08:30"
        birthday.reminder?.name = "Joey's birthday"
        dates.set(.date(birthday), at: FieldPath(fieldID: "f-birthday"))
        changes = dates.changes()

        #expect(changes.reminders == ["f-birthday": ReminderInput(cadence: .yearly, interval: 1, time: "08:30", name: "Joey's birthday")])
    }

    @Test func `a reminder alone is sent without the date, and turned off it is taken away`() throws {
        var dates = try draft("s-dates")
        guard case var .date(birthday) = value(dates, "f-birthday") else {
            Issue.record("Expected a date")
            return
        }
        birthday.reminder?.isOn = false
        dates.set(.date(birthday), at: FieldPath(fieldID: "f-birthday"))

        let changes = dates.changes()

        #expect(changes.fields.isEmpty)
        #expect(changes.reminders == ["f-birthday": ReminderInput?.none])
        #expect(String(bytes: changes.json(), encoding: .utf8) == #"{"reminders":{"f-birthday":null}}"#)
    }

    @Test func `a plain date never says its year is unknown`() throws {
        var dates = try draft("s-dates")
        dates.set(.date(DateDraft(day: Day(year: 2027, month: 3, day: 1), reminder: ReminderDraft())), at: FieldPath(fieldID: "f-audition"))

        let changes = dates.changes()

        #expect(changes.fields == ["f-audition": .string("2027-03-01")])
        #expect(changes.yearIsUnknown.isEmpty)
    }

    @Test func `a relation sends the id picked, or null once removed`() throws {
        var more = try draft("s-more")
        let monica = RelatedRecord(
            kind: .contact, id: "monicageller", name: "Monica Geller", initials: "MG", colour: nil, isPartial: false, entityType: nil
        )
        more.set(.relation(monica), at: FieldPath(fieldID: "f-friend"))
        #expect(more.changes().fields == ["f-friend": .string("monicageller")])

        more.set(.relation(nil), at: FieldPath(fieldID: "f-friend"))
        #expect(more.changes().fields == ["f-friend": .null])
    }

    @Test func `a file picked or removed needs a multipart body`() throws {
        var more = try draft("s-more")
        guard case var .file(file) = value(more, "f-headshot") else {
            Issue.record("Expected a file")
            return
        }
        file.removed = true
        more.set(.file(file), at: FieldPath(fieldID: "f-headshot"))
        #expect(more.changes().removedFiles == ["f-headshot"])
        #expect(more.changes().needsMultipart)

        let picked = PickedFile(name: "new.pdf", mimeType: "application/pdf", data: Data("pdf".utf8))
        file.picked = picked
        more.set(.file(file), at: FieldPath(fieldID: "f-headshot"))

        #expect(more.changes().files == ["f-headshot": picked])
        #expect(more.changes().removedFiles.isEmpty)
    }

    @Test func `rows are sent whole and in order: kept with their id, new without, removed left out`() throws {
        var more = try draft("s-more")
        more.addRow(to: "f-agents")
        more.set(.text("Bobby"), at: FieldPath(fieldID: "f-agents", row: 1, childID: "f-agent"))
        more.set(.text("Estelle Leonard"), at: FieldPath(fieldID: "f-agents", row: 0, childID: "f-agent"))

        #expect(more.changes().fields["f-agents"] == .array([
            .object(["id": .number(70), "values": .object(["f-agent": .string("Estelle Leonard")])]),
            .object(["values": .object(["f-agent": .string("Bobby")])]),
        ]))

        more.removeRow(0, from: "f-agents")

        #expect(more.changes().fields["f-agents"] == .array([.object(["values": .object(["f-agent": .string("Bobby")])])]))
    }

    @Test func `no row is added past the most a repeater takes, and a first row can be added to none`() throws {
        var more = try draft("s-more")
        more.addRow(to: "f-agents")
        more.addRow(to: "f-agents")

        guard case let .rows(rows) = value(more, "f-agents") else {
            Issue.record("Expected rows")
            return
        }
        #expect(rows.count == 2)
        #expect(rows.map(\.id) == ["70", "new-1"])
        #expect(more.paths.contains(FieldPath(fieldID: "f-agents", row: 1, childID: "f-agent")))

        more.removeRow(0, from: "f-agents")
        more.removeRow(0, from: "f-agents")
        more.addRow(to: "f-agents")
        guard case let .rows(again) = value(more, "f-agents") else {
            Issue.record("Expected rows")
            return
        }
        #expect(again.map(\.id) == ["new-2"])
    }
}
