// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The "Edit contact" sheet: what the web's Edit contact page does, section by section. It opens from
/// the contact the page already holds, offline too; each change is sent on its own, one at a time, and
/// shown only once the instance confirms it. A failure keeps what was typed. See
/// `specs/014-contact-edit/data-model.md` and `research.md`, R9.
@MainActor
@Observable
final class ContactEditViewModel {
    private(set) var state: ContactEditUiState
    let vaultID: String
    let contactID: String
    private let repository: ContactPageRepository

    init(vaultID: String, contactID: String, summary: ContactSummary, staleSince: Date?, repository: ContactPageRepository) {
        self.vaultID = vaultID
        self.contactID = contactID
        self.repository = repository
        state = ContactEditUiState(summary: summary, staleSince: staleSince)
    }

    // MARK: The name

    func change(_ field: NameField, to value: String) {
        guard value != state.name[field] else { return }
        state.name[field] = value
        state.fieldErrors[field] = nil
    }

    func changeNameOrder(_ order: NameOrder?) {
        state.name.nameOrder = order
    }

    /// Sends the parts of the name that changed, and returns the contact as the instance now reads
    /// it; nil when it was not saved, the sheet then says why and keeps what was typed.
    func saveName() async -> ContactSummary? {
        guard state.canSaveName else { return nil }
        let changes = state.name.changes(from: state.summary)
        start(.saveName)
        state.fieldErrors = [:]
        defer { state.running = nil }
        do {
            let summary = try await repository.saveName(changes, vaultID: vaultID, contactID: contactID)
            state.summary = summary
            state.name = NameDraft(summary)
            state.staleSince = nil
            return summary
        } catch {
            fail(.saveName, error)
            return nil
        }
    }

    // MARK: Deleting

    /// Asks first: nothing is sent before the person confirms.
    func askDelete() {
        guard state.canDelete, !state.isRunning else { return }
        state.isConfirmingDelete = true
    }

    func cancelDelete() {
        state.isConfirmingDelete = false
    }

    /// Deletes the contact; `state.deleted` is true once the instance confirms, and the phone no
    /// longer keeps it.
    func confirmDelete() async {
        state.isConfirmingDelete = false
        guard state.canDelete, !state.isRunning else { return }
        start(.delete)
        defer { state.running = nil }
        do {
            try await repository.delete(vaultID: vaultID, contactID: contactID)
            state.deleted = true
        } catch {
            fail(.delete, error)
        }
    }

    // MARK: Failures

    /// Sends again the change that failed.
    func tryAgain() async -> ContactSummary? {
        switch state.failed?.action {
        case .saveName:
            return await saveName()
        case .delete:
            await confirmDelete()
            return nil
        case nil:
            return nil
        }
    }

    func dismissFailure() {
        state.failed = nil
    }

    private func start(_ action: ContactEditUiState.Action) {
        state.running = action
        state.failed = nil
    }

    private func fail(_ action: ContactEditUiState.Action, _ error: ApiError) {
        let failure: EditFailure
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
            // The app leaves for the welcome screen, or the person left: nothing to say.
            return
        case let .failed(error) where error.isNetwork:
            failure = .offline
        case let .failed(error):
            failure = .other(error)
        case .notFound:
            failure = .gone
        case let .invalid(refusal):
            var fields: [NameField: String] = [:]
            for (key, message) in refusal.fields {
                if let field = NameField(rawValue: key) {
                    fields[field] = message
                }
            }
            if action == .saveName, !fields.isEmpty {
                // Said under each field, not again under the section.
                state.fieldErrors = fields
                return
            }
            failure = .refused(refusal.message)
        }
        state.failed = .init(action: action, failure: failure)
    }

    // MARK: Leaving

    /// Closes at once when nothing typed would be lost, and returns true; otherwise asks first. While
    /// a change is under way the sheet stays, so its outcome is not lost.
    func cancel() -> Bool {
        guard !state.isRunning else { return false }
        if state.hasUnsavedChanges {
            state.isConfirmingDiscard = true
            return false
        }
        return true
    }

    func keepEditing() {
        state.isConfirmingDiscard = false
    }
}
