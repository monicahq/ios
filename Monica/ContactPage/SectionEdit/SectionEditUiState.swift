// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the sheet editing a section shows: the section being typed, what is wrong with it, and the
/// save under way or the way it failed. See `specs/016-contact-section-edit/data-model.md`, "Screen state".
struct SectionEditUiState: Equatable {
    var draft: SectionDraft
    /// When the copy the sheet opened from was last confirmed; nil when it is up to date.
    var staleSince: Date?
    /// What is wrong with each field, found before sending or said by the instance.
    var problems: [FieldPath: FieldProblem] = [:]
    /// Why the last save failed, said at the top of the sheet.
    var failure: EditFailure?
    /// The field VoiceOver moves to: the first one with a problem.
    var focus: FieldPath?
    /// How many saves were refused, by the sheet's checks or the instance: each one is said and
    /// moves VoiceOver to `focus`, even when the problems are the same as before.
    var refusals = 0
    var isSaving = false
    var isConfirmingDiscard = false
    /// The contact or the section is no longer on the instance.
    var isGone = false
    var countries: CountryList = .notAsked
    /// The search of a relation field's record, while its list is open.
    var search: RecordSearch?
    /// What VoiceOver says after a change it cannot see, such as a row removed.
    var announcement: Announcement?

    init(draft: SectionDraft, staleSince: Date?) {
        self.draft = draft
        self.staleSince = staleSince
    }

    var canSave: Bool {
        draft.hasChanges && !isSaving
    }

    /// The countries an address offers, asked once per sheet.
    enum CountryList: Equatable {
        case notAsked
        case loading
        case loaded([Country])
        case failed(EditFailure)
    }

    /// Said by VoiceOver once.
    enum Announcement: Equatable {
        /// "Agents 2 removed."
        case rowRemoved(label: String, number: Int)
        /// A file picked that the field cannot take, said at once.
        case fileProblem(FieldProblem)
    }
}

/// The records found for a relation field.
struct RecordSearch: Equatable {
    let path: FieldPath
    let target: RelationTarget
    var query = ""
    var results: [RelatedRecord] = []
    var isSearching = false
    var failure: EditFailure?

    /// The search starts at two letters or digits, as the instance's does.
    var isLongEnough: Bool {
        query.filter { $0.isLetter || $0.isNumber }.count >= 2
    }
}
