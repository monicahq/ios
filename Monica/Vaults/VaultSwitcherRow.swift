// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A vault of the switcher's sheet: the vault, and whether it is the one the screen shows. See
/// `specs/010-vault-switcher-full-width/data-model.md`.
struct VaultSwitcherRow: Identifiable, Equatable {
    let vault: Vault
    let isCurrent: Bool

    var id: String {
        vault.id
    }

    /// "12 contacts", then "· Default" for the account's default vault.
    var subtitle: String {
        parts.joined(separator: " · ")
    }

    /// What VoiceOver reads: "Personal, 12 contacts, Default", with pauses instead of the dot.
    var accessibilityLabel: String {
        ([vault.name] + parts).joined(separator: ", ")
    }

    private var parts: [String] {
        let contacts = String(localized: "vault_contacts \(vault.contactCount)")
        return vault.isDefault ? [contacts, String(localized: "vault_default")] : [contacts]
    }

    /// One row per vault, in the list's order; `current` is the id of the vault shown, if known.
    static func rows(vaults: [Vault], current: String?) -> [VaultSwitcherRow] {
        vaults.map { VaultSwitcherRow(vault: $0, isCurrent: $0.id == current) }
    }
}
