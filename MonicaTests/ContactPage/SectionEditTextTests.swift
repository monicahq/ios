// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing
import UniformTypeIdentifiers

/// The words of the sheet editing a section, in English and French. See
/// `specs/016-contact-section-edit/research.md`, R14.
struct SectionEditTextTests {
    private let english = Locale(identifier: "en_US")
    private let french = Locale(identifier: "fr_FR")

    @Test func `each problem is said in words`() {
        #expect(problemText(.required, locale: english) == "This field is required.")
        #expect(problemText(.notANumber, locale: english) == "Enter a number.")
        #expect(problemText(.outOfRange(min: 0, max: 300), locale: english) == "Enter a number between 0 and 300.")
        #expect(problemText(.outOfRange(min: 1.5, max: nil), locale: english) == "Enter a number of at least 1.5.")
        #expect(problemText(.outOfRange(min: nil, max: 9), locale: english) == "Enter a number of at most 9.")
        #expect(problemText(.outOfRange(min: nil, max: nil), locale: english) == "Enter a number.")
        #expect(problemText(.durationTooShort, locale: english) == "Enter at least one minute.")
        #expect(problemText(.fileTooLarge(max: 2_000_000), locale: english) == "This file is too large: 2 MB at most.")
        #expect(problemText(.fileKindRefused, locale: english) == "This kind of file is not accepted here.")
        #expect(problemText(.fileUnreadable, locale: english) == "This file cannot be read.")
        #expect(problemText(.tooManyRows(max: 1), locale: english) == "This field takes 1 row at most.")
        #expect(problemText(.tooManyRows(max: 3), locale: english) == "This field takes 3 rows at most.")
        #expect(problemText(.tooFewRows(min: 2), locale: english) == "This field needs 2 rows at least.")
        #expect(problemText(.reminderNeedsADate, locale: english) == "Add a date for the reminder.")
        #expect(problemText(.instance("Too long."), locale: english) == "Too long.")
    }

    @Test func `the problems are said in French too`() {
        #expect(problemText(.required, locale: french) == "Ce champ est obligatoire.")
        #expect(problemText(.outOfRange(min: 0, max: 2.5), locale: french) == "Saisissez un nombre entre 0 et 2,5.")
        #expect(problemText(.tooManyRows(max: 2), locale: french) == "Ce champ accepte 2 lignes au maximum.")
    }

    @Test func `the bounds of a number are said before anything is wrong`() {
        #expect(boundsText(min: 0, max: 300, locale: english) == "Between 0 and 300.")
        #expect(boundsText(min: 1, max: nil, locale: english) == "At least 1.")
        #expect(boundsText(min: nil, max: 5, locale: english) == "At most 5.")
        #expect(boundsText(min: nil, max: nil, locale: english) == nil)
    }

    @Test func `a reminder's repeat is said with its interval`() {
        #expect(intervalText(.once, interval: 1, locale: english) == "Once")
        #expect(intervalText(.weekly, interval: 1, locale: english) == "Every week")
        #expect(intervalText(.monthly, interval: 3, locale: english) == "Every 3 months")
        #expect(intervalText(.yearly, interval: 2, locale: french) == "Tous les 2 ans")
        #expect(ReminderRepeat.Cadence.allCases.map { cadenceText($0, locale: english) } == ["Once", "Weekly", "Monthly", "Yearly"])
        #expect(cadenceText(.weekly, locale: french) == "Toutes les semaines")
    }

    @Test func `rows, sections and searches have their titles`() {
        #expect(rowTitle("Agents", number: 2, locale: english) == "Agents 2")
        #expect(announcementText(.rowRemoved(label: "Agents", number: 2), locale: english) == "Agents 2 removed.")
        #expect(sectionSavedText("Basic information", locale: english) == "Basic information saved.")
        #expect(sectionSavedText("", locale: english) == "Section saved.")
        #expect(sectionTitle("", locale: french) == "Section")
        #expect(recordSearchTitle(.contact, locale: english) == "Choose a contact")
        #expect(recordSearchTitle(.entity(typeID: "et-org", typeName: "Organization"), locale: english) == "Choose Organization")
        #expect(recordSearchTitle(.entity(typeID: nil, typeName: nil), locale: english) == "Choose a record")
    }

    @Test func `Files offers the kinds of file a field takes`() {
        #expect(fileContentTypes([]) == [.item])
        #expect(fileContentTypes(["image/*", "application/pdf"]) == [.image, .pdf])
        #expect(fileContentTypes(["*/*", "video/*", "audio/*", "text/*"]) == [.item, .movie, .audio, .text])
    }

    @Test func `a refused save is said with the instance's reason, and a required label says so`() {
        #expect(refusedText(nil, locale: english) == "The section was not saved.")
        #expect(refusedText(.refused("Locked."), locale: english) == "The section was not saved. Locked.")
        #expect(refusedText(.offline, locale: english) == "The section was not saved.")
        #expect(fieldLabelText("Job", isRequired: true, locale: english) == "Job, required")
        #expect(fieldLabelText("Job", isRequired: true, locale: french) == "Job, obligatoire")
        #expect(fieldLabelText("Job", isRequired: false, locale: english) == "Job")
        #expect(announcementText(.fileProblem(.fileKindRefused), locale: english) == "This kind of file is not accepted here.")
    }
}
