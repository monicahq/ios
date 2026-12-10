// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit

// Previews of the list of vaults: every state, and every state of a card.

@MainActor
private func vaultsPreview(_ state: VaultsUiState) -> some View {
    VaultsScreen(
        state: state, account: AccountBadge(name: "Michael Scott"),
        onVaultTap: { _ in }, onNewVault: {}, onRefresh: {}, onTryAgain: {}, onDismissRefreshMessage: {}, onAccount: {},
        now: previewNow
    )
}

private let previewNow = Date(timeIntervalSince1970: 1_800_000_000)

/// Before Monica PR #8062: no visit, faces nor dates.
private let previewVaults = [
    Vault(id: "1", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 25),
    Vault(id: "2", name: "Family", description: nil, colour: .green, isDefault: false, contactCount: 1),
    Vault(id: "3", name: "Work", description: nil, colour: .ochre, isDefault: false, contactCount: 0),
]

private let pam = URL(string: "https://monica.test/api/v1/vaults/1/contacts/pam/avatar")

/// A photo for previews: a filled square, enough to see the circle it is drawn in.
private let previewPhoto: Data? = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96)).image { context in
    UIColor.systemTeal.setFill()
    context.fill(CGRect(x: 0, y: 0, width: 96, height: 96))
}.pngData()

/// Every state of a card with its details.
private let detailedVaults = [
    Vault(
        id: "1", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 25,
        lastVisitedAt: previewNow.addingTimeInterval(-3 * 24 * 3600),
        faces: [
            Face(id: "pam", name: "Pam Beesly", avatarURL: pam),
            Face(id: "dwight", name: "Dwight Schrute"),
            Face(id: "jim", name: "Jim Halpert"),
            Face(id: "emoji", name: "🦆"),
        ],
        upcomingReminderCount: 2
    ),
    Vault(
        id: "2", name: "Family", description: nil, colour: .green, isDefault: false, contactCount: 3,
        lastVisitedAt: previewNow.addingTimeInterval(-2 * 3600),
        faces: [Face(id: "a", name: "Angela Martin"), Face(id: "o", name: "Oscar Martinez"), Face(id: "k", name: "Kevin Malone")],
        upcomingReminderCount: 1234
    ),
    Vault(
        id: "3", name: "Work", description: nil, colour: .ochre, isDefault: false, contactCount: 0,
        faces: [], upcomingReminderCount: 0
    ),
]

private let detailedState = VaultsUiState(
    content: .loaded(detailedVaults),
    avatars: [pam].compactMap(\.self).reduce(into: [:]) { $0[$1] = previewPhoto }
)

#Preview("Details") {
    vaultsPreview(detailedState)
}

#Preview("Details, dark") {
    vaultsPreview(detailedState)
        .preferredColorScheme(.dark)
}

#Preview("Details, initials only (offline)") {
    vaultsPreview(VaultsUiState(content: .loaded(detailedVaults), staleSince: previewNow.addingTimeInterval(-3 * 3600)))
}

#Preview("Details, largest text, dark") {
    vaultsPreview(detailedState)
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

#Preview("Details, French") {
    vaultsPreview(detailedState)
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Vaults") {
    vaultsPreview(VaultsUiState(content: .loaded(previewVaults)))
}

#Preview("Vaults, dark, could not refresh") {
    vaultsPreview(VaultsUiState(content: .loaded(previewVaults), refreshFailed: true))
        .preferredColorScheme(.dark)
}

#Preview("Vaults, offline") {
    vaultsPreview(VaultsUiState(content: .loaded(previewVaults), staleSince: .now.addingTimeInterval(-3 * 3600)))
}

#Preview("Vaults, dark, offline, could not refresh") {
    vaultsPreview(VaultsUiState(content: .loaded(previewVaults), refreshFailed: true, staleSince: .now.addingTimeInterval(-3 * 3600)))
        .preferredColorScheme(.dark)
}

#Preview("Empty") {
    vaultsPreview(VaultsUiState(content: .loaded([])))
}

#Preview("Failed") {
    vaultsPreview(VaultsUiState(content: .failed(.unreachable)))
}
