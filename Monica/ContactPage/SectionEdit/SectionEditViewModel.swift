// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The sheet editing one section of a contact's page. It opens from the section the page holds,
/// offline too; Save checks what it can, then sends only what changed, in one call. A failure keeps
/// everything typed. See `specs/016-contact-section-edit/data-model.md` and `research.md`, R5–R10.
@MainActor
@Observable
final class SectionEditViewModel {
    private(set) var state: SectionEditUiState
    let vaultID: String
    let contactID: String
    private let repository: ContactPageRepository
    private let search: SearchRepository

    init(
        vaultID: String,
        contactID: String,
        section: TemplateSection,
        staleSince: Date?,
        repository: ContactPageRepository,
        search: SearchRepository,
        locale: Locale = .current
    ) {
        self.vaultID = vaultID
        self.contactID = contactID
        self.repository = repository
        self.search = search
        state = SectionEditUiState(draft: SectionDraft(section: section, locale: locale), staleSince: staleSince)
    }

    // MARK: Typing

    /// A field changed; its problem goes, it is checked again on Save.
    func set(_ value: FieldValue, at path: FieldPath) {
        state.draft.set(value, at: path)
        state.problems[path] = nil
        if path.row != nil {
            state.problems[FieldPath(fieldID: path.fieldID)] = nil
        }
    }

    func addRow(to fieldID: String) {
        state.draft.addRow(to: fieldID)
        state.problems[FieldPath(fieldID: fieldID)] = nil
    }

    func removeRow(_ index: Int, from fieldID: String) {
        let label = state.draft.editable(at: FieldPath(fieldID: fieldID))?.field.label ?? ""
        state.draft.removeRow(index, from: fieldID)
        state.problems = state.problems.filter { $0.key.fieldID != fieldID }
        state.announcement = .rowRemoved(label: label, number: index + 1)
    }

    func announced() {
        state.announcement = nil
    }

    /// A file picked on the phone, checked at once against what the field takes.
    func pick(_ file: PickedFile, at path: FieldPath) {
        guard case var .file(draft) = state.draft.editable(at: path)?.value else { return }
        draft.picked = file
        draft.removed = false
        set(.file(draft), at: path)
        state.problems[path] = state.draft.check()[path]
        if let problem = state.problems[path] {
            state.announcement = .fileProblem(problem)
        }
    }

    /// The file chosen could not be read: nothing changes but the line under the field.
    func pickFailed(at path: FieldPath) {
        state.problems[path] = .fileUnreadable
        state.announcement = .fileProblem(.fileUnreadable)
    }

    func removeFile(at path: FieldPath) {
        guard case var .file(draft) = state.draft.editable(at: path)?.value else { return }
        draft.picked = nil
        draft.removed = draft.kept != nil
        set(.file(draft), at: path)
    }

    // MARK: Saving

    /// Checks, then sends what changed, and returns the contact as the instance now reads it; nil
    /// when nothing was saved, the sheet then says why and keeps what was typed.
    func save() async -> ContactSummary? {
        guard state.canSave else { return nil }
        let problems = state.draft.check()
        guard problems.isEmpty else {
            show(problems)
            return nil
        }
        state.isSaving = true
        state.failure = nil
        state.problems = [:]
        defer { state.isSaving = false }
        do {
            return try await repository.saveSection(
                state.draft.changes(), sectionID: state.draft.sectionID, vaultID: vaultID, contactID: contactID
            )
        } catch {
            fail(error)
            return nil
        }
    }

    func tryAgain() async -> ContactSummary? {
        await save()
    }

    func dismissFailure() {
        state.failure = nil
    }

    /// A refused save: the problems under their fields, and the first one to move to.
    private func show(_ problems: [FieldPath: FieldProblem]) {
        state.problems = problems
        state.focus = state.draft.paths.first { problems[$0] != nil }
        state.refusals += 1
    }

    private func fail(_ error: ApiError) {
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
            // The app leaves for the welcome screen, or the person left: nothing to say.
            return
        case let .failed(error) where error.isNetwork:
            state.failure = .offline
        case let .failed(error):
            state.failure = .other(error)
        case .notFound:
            state.isGone = true
        case let .invalid(refusal):
            var problems: [FieldPath: FieldProblem] = [:]
            var unplaced: String?
            for key in refusal.fields.keys.sorted() {
                guard let message = refusal.fields[key] else { continue }
                if let path = FieldPath.from(errorKey: key), state.draft.editable(at: path) != nil {
                    problems[path] = problems[path] ?? .instance(message)
                } else {
                    unplaced = unplaced ?? message
                }
            }
            if problems.isEmpty || unplaced != nil {
                state.failure = .refused(unplaced ?? refusal.message)
            }
            show(problems)
        }
    }

    // MARK: Countries

    /// Asks the instance its countries the first time the list opens, or again after a failure.
    func loadCountries() async {
        switch state.countries {
        case .loaded, .loading: return
        case .notAsked, .failed: break
        }
        state.countries = .loading
        do {
            state.countries = try await .loaded(repository.countries())
        } catch {
            state.countries = .failed(Self.failure(error))
        }
    }

    // MARK: Relations

    /// Opens the search of the record a relation field points to.
    func startSearch(at path: FieldPath) {
        guard let target = state.draft.editable(at: path)?.field.offer?.relation else { return }
        state.search = RecordSearch(path: path, target: target)
    }

    /// Searches as the person types; the screen waits a moment between keys before calling it.
    func searchRecords(_ query: String) async {
        guard var search = state.search else { return }
        search.query = query
        search.failure = nil
        guard search.isLongEnough else {
            search.results = []
            state.search = search
            return
        }
        search.isSearching = true
        state.search = search
        do {
            let results = try await self.search.records(vaultID: vaultID, query: query, target: search.target)
            guard state.search?.query == query else { return }
            state.search?.results = results.filter { !($0.kind == .contact && $0.id == contactID) }
        } catch {
            guard state.search?.query == query else { return }
            state.search?.failure = Self.failure(error)
        }
        state.search?.isSearching = false
    }

    /// The record picked becomes the field's value, and the search closes.
    func choose(_ record: RelatedRecord) {
        guard let path = state.search?.path else { return }
        set(.relation(record), at: path)
        state.search = nil
    }

    func endSearch() {
        state.search = nil
    }

    private static func failure(_ error: ApiError) -> EditFailure {
        switch error {
        case let .failed(error) where error.isNetwork: .offline
        case let .failed(error): .other(error)
        case .notFound: .gone
        case let .invalid(refusal): .refused(refusal.message)
        }
    }

    // MARK: Leaving

    /// Closes at once when nothing typed would be lost, and returns true; otherwise asks first. While
    /// the save is under way the sheet stays, so its outcome is not lost.
    func cancel() -> Bool {
        guard !state.isSaving else { return false }
        if state.draft.hasChanges {
            state.isConfirmingDiscard = true
            return false
        }
        return true
    }

    func keepEditing() {
        state.isConfirmingDiscard = false
    }
}
