// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the "Edit contact" sheet shows: the contact as last confirmed, the name as it is typed, and
/// the one change under way or the way the last one failed. See
/// `specs/014-contact-edit/data-model.md`, "EditAction state" and "Availability".
struct ContactEditUiState: Equatable {
    /// A change the sheet sends to the instance. One at a time.
    enum Action: Equatable {
        case saveName
        case delete
    }

    /// The contact as the instance last confirmed it; what the name is compared with.
    var summary: ContactSummary
    /// When the copy the sheet opened from was last confirmed; nil when it is up to date.
    var staleSince: Date?
    var name: NameDraft
    /// The change under way, if any.
    var running: Action?
    /// How the last change failed, shown under its section until the next one starts.
    var failed: FailedAction?

    /// The instance's message for each part of the name it refused.
    var fieldErrors: [NameField: String] = [:]
    var isConfirmingDiscard = false
    var isConfirmingDelete = false
    /// The contact was deleted: the sheet and the page close.
    var deleted = false

    init(summary: ContactSummary, staleSince: Date?) {
        self.summary = summary
        self.staleSince = staleSince
        name = NameDraft(summary)
    }

    var isRunning: Bool {
        running != nil
    }

    /// Whether leaving loses something typed.
    var hasUnsavedChanges: Bool {
        name.hasChanges(from: summary)
    }

    var canSaveName: Bool {
        hasUnsavedChanges && !isRunning
    }

    /// The contact that represents the person stays (display only: the instance decides).
    var canDelete: Bool {
        !summary.isMe
    }

    /// The failure of `action`, if it is the last one that failed.
    func failure(of action: Action) -> EditFailure? {
        failed?.action == action ? failed?.failure : nil
    }

    struct FailedAction: Equatable {
        let action: Action
        let failure: EditFailure
    }
}

/// Why a change of the sheet did not happen.
enum EditFailure: Equatable {
    /// The instance cannot be reached: "Try again" sends the same change.
    case offline
    /// The instance refused it, in its own words.
    case refused(String)
    /// The contact is no longer on the instance.
    case gone
    case other(AuthError)
}
