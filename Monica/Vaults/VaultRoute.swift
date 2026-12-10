// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The tabs of a vault that work in the app.
enum VaultTab: Hashable {
    case dashboard
    case people
}

/// Where the list of vaults can lead: a vault, on one of its tabs.
struct VaultDestination: Hashable {
    let id: String
    var tab: VaultTab = .dashboard

    /// Where choosing vault `id` in the vault menu leads from this vault, shown on `tab`: the other
    /// vault on the same tab; nil for this vault, which stays.
    func switching(to id: String, on tab: VaultTab) -> VaultDestination? {
        id == self.id ? nil : VaultDestination(id: id, tab: tab)
    }
}

/// The vault search, opened from vault `vaultID`'s dashboard.
struct SearchDestination: Hashable {
    let vaultID: String
}

/// A contact's page, opened from People, a search result or another contact's page.
struct ContactDestination: Hashable {
    let vaultID: String
    let contactID: String
}

/// Where the list of vaults leads, in its navigation stack: a vault, then above it its search and
/// the contacts opened.
enum VaultsDestination: Hashable {
    case vault(VaultDestination)
    case search(SearchDestination)
    case contact(ContactDestination)
    /// A contact's whole timeline (`specs/015-contact-timeline`).
    case timeline(ContactDestination)
}

extension [VaultsDestination] {
    /// The path back to the vault under everything opened above it: what a tab of the tab bar drawn
    /// on a contact's page leads to (`specs/009-contact-view/research.md`, R7). Unchanged without a
    /// vault.
    func backToVault() -> [VaultsDestination] {
        guard let index = lastIndex(where: {
            if case .vault = $0 {
                true
            } else {
                false
            }
        }) else { return self }
        return Array(self[...index])
    }
}

extension [VaultsDestination] {
    /// The path once `contact`'s page is opened: on top, unless it already is, so a row tapped twice
    /// opens it once (`specs/013-vault-dashboard-contact-links/research.md`, R4).
    func opening(_ contact: ContactDestination) -> [VaultsDestination] {
        last == .contact(contact) ? self : self + [.contact(contact)]
    }

    /// The path once `contact`'s whole timeline is opened: on top, unless it already is.
    func openingTimeline(_ contact: ContactDestination) -> [VaultsDestination] {
        last == .timeline(contact) ? self : self + [.timeline(contact)]
    }

    /// The path once `contact` is deleted: every page of theirs, and their whole timeline, leave it;
    /// the rest stays in order.
    func removingContact(_ contact: ContactDestination) -> [VaultsDestination] {
        filter { $0 != .contact(contact) && $0 != .timeline(contact) }
    }
}

/// A tab asked of the vault from above it, from the tab bar of a contact's page. Each request is new,
/// even for the same tab.
struct VaultTabRequest: Equatable {
    let tab: VaultTab
    let serial: Int
}

/// A vault: its Dashboard and People screens and the tab bar between them. Both screens stay alive
/// once shown, so each keeps its rows and its scroll position when the person comes back
/// (specs/007-contacts-list/research.md, R8). People is built the first time it is chosen.
struct VaultRoute: View {
    @State var dashboard: DashboardViewModel
    let makePeople: () -> PeopleViewModel
    @State var tab: VaultTab
    let account: AccountBadge
    let onAccount: () -> Void
    /// Another vault was chosen in the menu, while this tab was shown.
    let onSwitchVault: (String, VaultTab) -> Void
    let onAllVaults: () -> Void
    let onSearch: () -> Void
    /// The last tab asked from a page above the vault.
    var tabRequest: VaultTabRequest?
    /// Opens a contact's page from People or the dashboard.
    var onOpenContact: (String) -> Void = { _ in }

    @State private var people: PeopleViewModel?

    var body: some View {
        ZStack {
            DashboardRoute(
                viewModel: dashboard,
                account: account,
                onAccount: onAccount,
                onSwitchVault: { onSwitchVault($0, .dashboard) },
                onAllVaults: onAllVaults,
                onSearch: onSearch,
                onOpenContact: onOpenContact
            )
            .shown(tab == .dashboard)
            if let people {
                PeopleRoute(
                    viewModel: people,
                    account: account,
                    onAccount: onAccount,
                    onSwitchVault: { onSwitchVault($0, .people) },
                    onAllVaults: onAllVaults,
                    onOpen: onOpenContact
                )
                .shown(tab == .people)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VaultTabBarView(selection: tab) { select($0) }
        }
        // The navigation bar is hidden: the escape gesture still leads back to the vaults, from
        // either tab or the tab bar.
        .accessibilityAction(.escape, onAllVaults)
        .onAppear { select(tab) }
        .onChange(of: tabRequest) { _, request in
            if let request {
                select(request.tab)
            }
        }
    }

    private func select(_ tab: VaultTab) {
        if tab == .people, people == nil {
            people = makePeople()
        }
        self.tab = tab
    }
}

private extension View {
    /// Keeps a screen in place, with its state, but out of sight, touch and VoiceOver when it is not
    /// the tab shown.
    func shown(_ isShown: Bool) -> some View {
        opacity(isShown ? 1 : 0)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }
}
