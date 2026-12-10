// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import UniformTypeIdentifiers

// The words of the sheet editing a section that depend on what it holds, decided without a view.
// See `specs/016-contact-section-edit/contracts/ui.md` and `research.md`, R14.

private func text(_ value: String.LocalizationValue, locale: Locale) -> String {
    String(localized: value, bundle: localizedBundle(for: locale), locale: locale)
}

/// What is wrong with a field, under it.
func problemText(_ problem: FieldProblem, locale: Locale) -> String {
    switch problem {
    case let .outOfRange(min, max):
        rangeProblemText(min: min, max: max, locale: locale)
    case let .fileTooLarge(max):
        text("section_edit_problem_file_size \(fileSizeText(max, locale: locale))", locale: locale)
    case let .tooManyRows(max):
        text("section_edit_problem_too_many \(max)", locale: locale)
    case let .tooFewRows(min):
        text("section_edit_problem_too_few \(min)", locale: locale)
    case let .instance(message):
        message
    case .required, .notANumber, .durationTooShort, .fileKindRefused, .fileUnreadable, .reminderNeedsADate:
        localizedText(problemKey(problem), locale: locale)
    }
}

/// The key of a problem said in fixed words.
private func problemKey(_ problem: FieldProblem) -> String {
    switch problem {
    case .required: "section_edit_problem_required"
    case .durationTooShort: "section_edit_problem_duration"
    case .fileKindRefused: "section_edit_problem_file_kind"
    case .fileUnreadable: "section_edit_problem_file_unreadable"
    case .reminderNeedsADate: "section_edit_problem_reminder"
    default: "section_edit_problem_number"
    }
}

/// A number out of its field's bounds.
private func rangeProblemText(min: Double?, max: Double?, locale: Locale) -> String {
    switch (min, max) {
    case let (min?, max?):
        text("section_edit_problem_between \(numberText(min, locale: locale)) \(numberText(max, locale: locale))", locale: locale)
    case let (min?, nil): text("section_edit_problem_at_least \(numberText(min, locale: locale))", locale: locale)
    case let (nil, max?): text("section_edit_problem_at_most \(numberText(max, locale: locale))", locale: locale)
    case (nil, nil): localizedText("section_edit_problem_number", locale: locale)
    }
}

/// The bounds a number field takes, under it before anything is wrong: "Between 0 and 300."
func boundsText(min: Double?, max: Double?, locale: Locale) -> String? {
    switch (min, max) {
    case let (min?, max?): text(
            "section_edit_between \(numberText(min, locale: locale)) \(numberText(max, locale: locale))",
            locale: locale
        )
    case let (min?, nil): text("section_edit_at_least \(numberText(min, locale: locale))", locale: locale)
    case let (nil, max?): text("section_edit_at_most \(numberText(max, locale: locale))", locale: locale)
    case (nil, nil): nil
    }
}

/// "Every week", "Every 2 months": the interval of a reminder that comes back.
func intervalText(_ cadence: ReminderRepeat.Cadence, interval: Int, locale: Locale) -> String {
    switch cadence {
    case .once: localizedText("section_edit_once", locale: locale)
    case .weekly: text("section_edit_every_weeks \(interval)", locale: locale)
    case .monthly: text("section_edit_every_months \(interval)", locale: locale)
    case .yearly: text("section_edit_every_years \(interval)", locale: locale)
    }
}

/// The name of a cadence in the Repeats menu.
func cadenceText(_ cadence: ReminderRepeat.Cadence, locale: Locale) -> String {
    switch cadence {
    case .once: localizedText("section_edit_once", locale: locale)
    case .weekly: localizedText("section_edit_weekly", locale: locale)
    case .monthly: localizedText("section_edit_monthly", locale: locale)
    case .yearly: localizedText("section_edit_yearly", locale: locale)
    }
}

/// A size in bytes as people read it: "2 MB".
func fileSizeText(_ bytes: Int, locale: Locale) -> String {
    Int64(bytes).formatted(.byteCount(style: .file).locale(locale))
}

/// The title of a repeater's row: "Agents 2".
func rowTitle(_ label: String, number: Int, locale: Locale) -> String {
    text("section_edit_row \(label) \(number)", locale: locale)
}

/// What VoiceOver says once a section is saved.
func sectionSavedText(_ title: String, locale: Locale) -> String {
    text("section_edit_saved \(sectionTitle(title, locale: locale))", locale: locale)
}

/// What VoiceOver says once a save is refused: that it was not, then why when the reason is not
/// under a field.
func refusedText(_ failure: EditFailure?, locale: Locale) -> String {
    let notSaved = localizedText("section_edit_not_saved", locale: locale)
    guard case let .refused(message) = failure else { return notSaved }
    return "\(notSaved) \(message)"
}

/// A field's label as VoiceOver reads it: "Job, required" for a field that cannot stay empty.
func fieldLabelText(_ label: String, isRequired: Bool, locale: Locale) -> String {
    isRequired ? text("section_edit_required_label \(label)", locale: locale) : label
}

/// A section's title, or "Section" for one without.
func sectionTitle(_ title: String, locale: Locale) -> String {
    title.isEmpty ? localizedText("section_edit_untitled", locale: locale) : title
}

/// What VoiceOver says of something the sheet changed out of sight.
func announcementText(_ announcement: SectionEditUiState.Announcement, locale: Locale) -> String {
    switch announcement {
    case let .rowRemoved(label, number):
        text("section_edit_row_removed \(rowTitle(label, number: number, locale: locale))", locale: locale)
    case let .fileProblem(problem):
        problemText(problem, locale: locale)
    }
}

/// The title of the list a relation is chosen from: "Choose a contact", "Choose Organization".
func recordSearchTitle(_ target: RelationTarget, locale: Locale) -> String {
    switch target {
    case .contact: localizedText("section_edit_choose_contact", locale: locale)
    case let .entity(_, name?) where !name.isEmpty: text("section_edit_choose_kind \(name)", locale: locale)
    case .entity: localizedText("section_edit_choose_record", locale: locale)
    }
}

private func numberText(_ number: Double, locale: Locale) -> String {
    number.formatted(.number.locale(locale))
}

/// The kinds of file Files offers for the MIME types the field takes; any file when it names none.
func fileContentTypes(_ mimeTypes: [String]) -> [UTType] {
    let types = mimeTypes.compactMap { mimeType -> UTType? in
        switch mimeType {
        case "*/*": .item
        case "image/*": .image
        case "video/*": .movie
        case "audio/*": .audio
        case "text/*": .text
        default: UTType(mimeType: mimeType)
        }
    }
    return types.isEmpty ? [.item] : types
}
