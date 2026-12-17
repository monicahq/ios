// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The Profile page: the person's photo, names and address, and the deletion of their account. It
/// shows the copy at once, offline too; each change is sent on its own and shown only once the
/// instance confirms it; a failure keeps what was typed. Passwords are emptied as soon as their
/// request ends. See `specs/017-settings-menu-profile/data-model.md` and `research.md`.
@MainActor
@Observable
final class ProfileViewModel {
    private(set) var state: ProfileUiState
    private let repository: ProfileRepository

    init(repository: ProfileRepository) {
        self.repository = repository
        let cached = repository.cached()
        state = ProfileUiState(profile: cached?.value)
    }

    // MARK: Loading

    /// Reads the profile from the instance. Fields being edited keep what was typed; offline, the
    /// copy shows with the day it was read.
    func load() async {
        if state.photo == nil {
            state.photo = repository.cachedPhoto(.large)
        }
        do {
            let profile = try await repository.profile()
            let wasEdited = state.profile.map { edited(from: $0) } ?? (names: false, email: false)
            show(profile, keepingNames: wasEdited.names, keepingEmail: wasEdited.email)
            state.staleSince = nil
            state.loadError = nil
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                return
            case let .failed(error) where state.profile == nil:
                state.loadError = error
            case .failed:
                state.staleSince = repository.cached()?.updatedAt
            case .notFound, .invalid:
                if state.profile == nil {
                    state.loadError = .unexpectedAnswer
                }
            }
        }
        state.photo = await repository.photo(.large)
    }

    // MARK: The names

    func change(_ field: ProfileField, to value: String) {
        switch field {
        case .firstName:
            guard value != state.firstName else { return }
            state.firstName = value
        case .lastName:
            guard value != state.lastName else { return }
            state.lastName = value
        case .email:
            guard value != state.email else { return }
            state.email = value
        case .password:
            state.password = value
        case .photo:
            return
        }
        state.fieldErrors[field] = nil
        state.notice = nil
    }

    /// Sends both names, trimmed, once neither is empty or too long. Returns true when saved.
    @discardableResult
    func saveName() async -> Bool {
        guard state.canSaveName else { return false }
        let first = ProfileUiState.cleaned(state.firstName)
        let last = ProfileUiState.cleaned(state.lastName)
        state.fieldErrors[.firstName] = Self.nameProblem(first)
        state.fieldErrors[.lastName] = Self.nameProblem(last)
        guard state.fieldErrors[.firstName] == nil, state.fieldErrors[.lastName] == nil else { return false }
        start(.saveName)
        defer { state.running = nil }
        do {
            let profile = try await repository.saveName(firstName: first, lastName: last)
            show(profile, keepingNames: false, keepingEmail: true)
            state.notice = .nameSaved
            return true
        } catch {
            fail(.saveName, error)
            return false
        }
    }

    private static func nameProblem(_ name: String) -> String? {
        if name.isEmpty {
            return String(localized: "profile_name_required")
        }
        if name.count > ProfileUiState.maximumLength {
            return String(localized: "profile_name_too_long")
        }
        return nil
    }

    // MARK: The photo

    /// Prepares the picture picked, then sends it. Returns true when the instance took it.
    @discardableResult
    func pickPhoto(_ data: Data) async -> Bool {
        guard state.canChoosePhoto else { return false }
        start(.uploadPhoto)
        defer { state.running = nil }
        let jpeg: Data
        switch await preparedPhoto(data) {
        case let .ready(prepared):
            jpeg = prepared
        case .tooLarge:
            state.fieldErrors[.photo] = String(localized: "profile_photo_too_large")
            return false
        case .unreadable:
            state.fieldErrors[.photo] = String(localized: "profile_photo_unreadable")
            return false
        }
        do {
            let profile = try await repository.uploadPhoto(jpeg)
            show(profile, keepingNames: true, keepingEmail: true)
            state.photo = await repository.photo(.large)
            state.notice = .photoSaved
            return true
        } catch .notFound {
            // Uploads were switched off meanwhile: the page stops offering them.
            state.profile?.uploadsAvailable = false
            state.fieldErrors[.photo] = String(localized: "profile_uploads_unavailable")
            return false
        } catch {
            fail(.uploadPhoto, error)
            return false
        }
    }

    /// The picture picked could not be loaded from the library.
    func photoPickFailed() {
        state.fieldErrors[.photo] = String(localized: "profile_photo_unreadable")
    }

    /// Asks first: nothing is removed before the person confirms.
    func askRemovePhoto() {
        guard state.canRemovePhoto else { return }
        state.isConfirmingPhotoRemoval = true
    }

    func cancelRemovePhoto() {
        state.isConfirmingPhotoRemoval = false
    }

    @discardableResult
    func confirmRemovePhoto() async -> Bool {
        state.isConfirmingPhotoRemoval = false
        guard state.canRemovePhoto else { return false }
        start(.removePhoto)
        defer { state.running = nil }
        do {
            let profile = try await repository.removePhoto()
            show(profile, keepingNames: true, keepingEmail: true)
            state.photo = nil
            state.notice = .photoRemoved
            return true
        } catch {
            fail(.removePhoto, error)
            return false
        }
    }

    // MARK: Shared

    func dismissFailure() {
        state.failed = nil
    }

    /// Which fields differ from what `profile` holds.
    private func edited(from profile: Profile) -> (names: Bool, email: Bool) {
        (state.hasNameChanges, ProfileUiState.cleaned(state.email) != profile.email)
    }

    private func show(_ profile: Profile, keepingNames: Bool, keepingEmail: Bool) {
        let (first, last, typedEmail) = (state.firstName, state.lastName, state.email)
        state.profile = profile
        state.reset(to: profile)
        if keepingNames {
            (state.firstName, state.lastName) = (first, last)
        }
        if keepingEmail {
            state.email = typedEmail
        }
        state.staleSince = nil
    }

    private func start(_ action: ProfileAction) {
        state.running = action
        state.failed = nil
        state.notice = nil
    }

    private func fail(_ action: ProfileAction, _ error: ApiError) {
        let failure: EditFailure
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
            // The app leaves for the welcome screen: nothing to say.
            return
        case let .failed(error) where error.isNetwork:
            failure = .offline
        case let .failed(error):
            failure = .other(error)
        case .notFound:
            failure = .other(.unexpectedAnswer)
        case let .invalid(refusal):
            var fields: [ProfileField: String] = [:]
            for (key, message) in refusal.fields {
                if let field = ProfileField(rawValue: key) {
                    fields[field] = message
                }
            }
            if !fields.isEmpty {
                // Said under each field it concerns, not again under the group.
                state.fieldErrors.merge(fields) { $1 }
                return
            }
            failure = .refused(refusal.fields.values.first ?? refusal.message)
        }
        state.failed = .init(action: action, failure: failure)
    }
}

/// The address and the deletion of the account, both confirmed with the password.
extension ProfileViewModel {
    // MARK: The address

    /// Asks for the password before anything is sent.
    func askEmailChange() {
        guard state.canSaveEmail else { return }
        state.password = ""
        state.fieldErrors[.password] = nil
        state.failed = nil
        state.isAskingPassword = true
    }

    /// The prompt closed by itself (it closes when one of its buttons is tapped): what is typed stays
    /// until the request ends.
    func passwordPromptClosed() {
        state.isAskingPassword = false
    }

    func cancelPasswordPrompt() {
        state.isAskingPassword = false
        state.password = ""
        state.fieldErrors[.password] = nil
    }

    /// Sends the new address with the password. A wrong password asks again; a refused address says
    /// why under it. Returns true when changed.
    @discardableResult
    func confirmPassword() async -> Bool {
        state.isAskingPassword = false
        let password = state.password
        guard !password.isEmpty, state.canSaveEmail else { return false }
        // The instance keeps addresses in lower case and refuses any other.
        let email = ProfileUiState.cleaned(state.email).lowercased()
        start(.changeEmail)
        defer {
            state.running = nil
            state.password = ""
        }
        do {
            let profile = try await repository.changeEmail(email, password: password)
            show(profile, keepingNames: true, keepingEmail: false)
            state.notice = .emailSent(profile.email)
            return true
        } catch let .invalid(refusal) where refusal.fields["password"] != nil {
            state.fieldErrors[.password] = refusal.fields["password"]
            state.isAskingPassword = true
            return false
        } catch {
            fail(.changeEmail, error)
            return false
        }
    }

    // MARK: Deleting the account

    func askDelete() {
        guard state.canDelete else { return }
        state.password = ""
        state.fieldErrors[.password] = nil
        state.failed = nil
        state.isDeleting = true
    }

    /// Closes the sheet, unless the deletion is under way.
    func cancelDelete() {
        guard state.running != .deleteAccount else { return }
        state.isDeleting = false
        state.password = ""
        state.fieldErrors[.password] = nil
        if state.failed?.action == .deleteAccount {
            state.failed = nil
        }
    }

    /// Deletes the account with the password typed in the sheet; the session then ends. Errors stay
    /// in the sheet.
    func confirmDelete() async {
        let password = state.password
        guard !password.isEmpty, state.canDelete else { return }
        start(.deleteAccount)
        state.fieldErrors[.password] = nil
        defer {
            state.running = nil
            state.password = ""
        }
        do {
            try await repository.deleteAccount(password: password)
            state.deleted = true
        } catch let .invalid(refusal) where refusal.fields["password"] != nil {
            state.fieldErrors[.password] = refusal.fields["password"]
        } catch {
            fail(.deleteAccount, error)
        }
    }
}
