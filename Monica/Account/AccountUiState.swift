// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Everything the account button and the settings menu show: who is signed in, where, which settings
/// page is open, and the ways out.
struct AccountUiState: Equatable {
    var name: String
    var instanceURL: String
    var email = ""
    /// The 96 pixel photo, kept with the photos in the offline copy; nil shows the initials.
    var photo: Data?
    var isMenuOpen = false
    /// The settings page shown in place of the vaults; nil shows the vaults.
    var page: SettingsPage?
    var isConfirmingLogout = false
    var sheet: InstanceSheetState?
    /// The checked address the person asked to switch to, while they confirm it signs them out.
    var confirmSwitchTo: String?
    /// Something to tell the person while they stay signed in (offline, not allowed...).
    var message: AuthError?

    /// The letters on the account button; nil when the name has none, so a symbol is shown.
    var initials: String? {
        personInitials(name)
    }

    /// What the account button shows.
    var badge: AccountBadge {
        AccountBadge(name: name, photo: photo)
    }
}
