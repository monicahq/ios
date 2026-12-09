// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What a section being edited finds wrong before sending. See
/// `specs/016-contact-section-edit/data-model.md`, "Validation rules".
struct SectionDraftCheckTests {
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

    // MARK: Checks

    @Test func `a required field emptied, a number out of bounds and a bad duration are found before sending`() throws {
        var basics = try draft("s-basics")
        basics.set(.text(" "), at: FieldPath(fieldID: "f-job"))
        basics.set(.number("400"), at: FieldPath(fieldID: "f-height"))
        basics.set(.duration(hours: "0", minutes: "0"), at: FieldPath(fieldID: "f-commute"))
        basics.set(.choice(nil), at: FieldPath(fieldID: "f-gender"))

        #expect(basics.check() == [
            FieldPath(fieldID: "f-job"): .required,
            FieldPath(fieldID: "f-height"): .outOfRange(min: 0, max: 300),
            FieldPath(fieldID: "f-commute"): .durationTooShort,
            FieldPath(fieldID: "f-gender"): .required,
        ])

        basics.set(.number("tall"), at: FieldPath(fieldID: "f-height"))
        basics.set(.duration(hours: "x", minutes: ""), at: FieldPath(fieldID: "f-commute"))

        #expect(basics.check()[FieldPath(fieldID: "f-height")] == .notANumber)
        #expect(basics.check()[FieldPath(fieldID: "f-commute")] == .notANumber)
    }

    @Test func `a field left as it was is not checked`() throws {
        var section = try FakeMonica.joeySection("s-basics")
        let fields = section.fields.map { field in
            var field = field
            if field.id == "f-job" {
                field.input = nil
            }
            return field
        }
        section = TemplateSection(id: section.id, title: section.title, fields: fields)

        #expect(SectionDraft(section: section).check().isEmpty)
    }

    @Test func `a reminder needs a date, a file must fit, and rows stay within bounds`() throws {
        var dates = try draft("s-dates")
        var reminder = ReminderDraft()
        reminder.isOn = true
        dates.set(.date(DateDraft(day: nil, reminder: reminder)), at: FieldPath(fieldID: "f-audition"))
        #expect(dates.check() == [FieldPath(fieldID: "f-audition"): .reminderNeedsADate])

        var more = try draft("s-more")
        let big = PickedFile(name: "big.pdf", mimeType: "application/pdf", data: Data(count: 3000))
        more.set(.file(FileDraft(picked: big)), at: FieldPath(fieldID: "f-headshot"))
        #expect(more.check()[FieldPath(fieldID: "f-headshot")] == .fileTooLarge(max: 2000))

        let photo = PickedFile(name: "me.heic", mimeType: "image/heic", data: Data(count: 10))
        more.set(.file(FileDraft(picked: photo)), at: FieldPath(fieldID: "f-headshot"))
        #expect(more.check()[FieldPath(fieldID: "f-headshot")] == .fileKindRefused)
    }

    @Test func `a row's sub-field is checked where it sits`() throws {
        var section = try FakeMonica.joeySection("s-more")
        let fields = section.fields.map { field in
            guard field.id == "f-agents" else { return field }
            var copy = field
            copy.offer?.rowFields = field.offer?.rowFields?.map { child in
                var child = child
                child.isRequired = true
                return child
            }
            return copy
        }
        section = TemplateSection(id: section.id, title: section.title, fields: fields)
        var more = SectionDraft(section: section)
        more.addRow(to: "f-agents")

        #expect(more.check() == [FieldPath(fieldID: "f-agents", row: 1, childID: "f-agent"): .required])
    }

    @Test func `the kinds of file accepted match images by family`() {
        #expect(SectionDraft.accepts([], "anything/at-all"))
        #expect(SectionDraft.accepts(["image/*"], "image/heic"))
        #expect(SectionDraft.accepts(["application/pdf"], "Application/PDF"))
        #expect(!SectionDraft.accepts(["application/pdf"], "image/png"))
    }
}
