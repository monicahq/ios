// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the Profile page changes, and where a refusal is said. The raw value is the API's key.
enum ProfileField: String, Hashable, Sendable {
    case firstName = "first_name"
    case lastName = "last_name"
    case email
    case photo
    case password
}

/// A change the page sends to the instance, one at a time.
enum ProfileAction: Equatable, Sendable {
    case saveName
    case uploadPhoto
    case removePhoto
    case changeEmail
    case deleteAccount
}

/// What the page says once a change is done, and announces.
enum ProfileNotice: Equatable, Sendable {
    case nameSaved
    case photoSaved
    case photoRemoved
    /// The new address, which a message asks to confirm.
    case emailSent(String)

    /// The part of the page a notice is shown in.
    enum Group: Equatable {
        case photo
        case name
        case email
    }

    var group: Group {
        switch self {
        case .nameSaved: .name
        case .photoSaved, .photoRemoved: .photo
        case .emailSent: .email
        }
    }
}

/// What a notice says, shown under its part of the page and announced.
func noticeText(_ notice: ProfileNotice) -> String {
    switch notice {
    case .nameSaved: String(localized: "profile_name_saved")
    case .photoSaved: String(localized: "profile_photo_saved")
    case .photoRemoved: String(localized: "profile_photo_removed")
    case let .emailSent(email): String(format: String(localized: "profile_email_sent"), email)
    }
}

/// Everything the Profile page and its deletion sheet show. See
/// `specs/017-settings-menu-profile/data-model.md`.
struct ProfileUiState: Equatable {
    struct FailedAction: Equatable {
        let action: ProfileAction
        let failure: EditFailure
    }

    /// The longest name or address the instance takes.
    static let maximumLength = 255

    /// The profile as last known; nil before the first answer when none was kept.
    var profile: Profile?
    /// The 192 pixel photo, kept with the photos in the offline copy.
    var photo: Data?
    /// Set when the page shows the copy kept on the phone because the instance cannot be reached.
    var staleSince: Date?
    /// Nothing kept and the instance could not answer.
    var loadError: AuthError?
    var firstName = ""
    var lastName = ""
    var email = ""
    var fieldErrors: [ProfileField: String] = [:]
    var running: ProfileAction?
    var failed: FailedAction?
    /// The password prompt of the address change shows.
    var isAskingPassword = false
    /// What is typed in a password field; emptied once the request ends, whatever its outcome.
    var password = ""
    var isConfirmingPhotoRemoval = false
    /// The deletion sheet shows.
    var isDeleting = false
    var notice: ProfileNotice?
    /// The instance deleted the account.
    var deleted = false

    init(profile: Profile? = nil, staleSince: Date? = nil) {
        self.profile = profile
        self.staleSince = staleSince
        if let profile {
            reset(to: profile)
        }
    }

    /// Makes the fields show `profile`.
    mutating func reset(to profile: Profile) {
        firstName = profile.firstName
        lastName = profile.lastName
        email = profile.email
    }

    var isRunning: Bool {
        running != nil
    }

    var hasNameChanges: Bool {
        guard let profile else { return false }
        return Self.cleaned(firstName) != profile.firstName || Self.cleaned(lastName) != profile.lastName
    }

    var canSaveName: Bool {
        hasNameChanges && !isRunning
    }

    var canChangeEmail: Bool {
        profile?.hasPassword == true
    }

    var canSaveEmail: Bool {
        guard let profile, canChangeEmail, !isRunning else { return false }
        let typed = Self.cleaned(email)
        return !typed.isEmpty && typed != profile.email
    }

    var canChoosePhoto: Bool {
        profile?.uploadsAvailable == true && !isRunning
    }

    var canRemovePhoto: Bool {
        profile?.hasPhoto == true && !isRunning
    }

    var canDelete: Bool {
        profile?.hasPassword == true && !isRunning
    }

    var canConfirmPassword: Bool {
        !password.isEmpty && !isRunning
    }

    func failure(of action: ProfileAction) -> EditFailure? {
        failed?.action == action ? failed?.failure : nil
    }

    /// The text without spaces around it.
    static func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
