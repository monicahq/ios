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

/// Where the list of vaults leads, in its navigation stack: a vault, then above it its search.
enum VaultsDestination: Hashable {
    case vault(VaultDestination)
    case search(SearchDestination)
}

/// A vault: its Dashboard and People screens and the tab bar between them. Both screens stay alive
/// once shown, so each keeps its rows and its scroll position when the person comes back
/// (specs/007-contacts-list/research.md, R8). People is built the first time it is chosen.
struct VaultRoute: View {
    @State var dashboard: DashboardViewModel
    let makePeople: () -> PeopleViewModel
    @State var tab: VaultTab
    let initials: String?
    let accountName: String
    let onAccount: () -> Void
    /// Another vault was chosen in the menu, while this tab was shown.
    let onSwitchVault: (String, VaultTab) -> Void
    let onAllVaults: () -> Void
    let onSearch: () -> Void

    @State private var people: PeopleViewModel?

    var body: some View {
        ZStack {
            DashboardRoute(
                viewModel: dashboard,
                initials: initials,
                accountName: accountName,
                onAccount: onAccount,
                onSwitchVault: { onSwitchVault($0, .dashboard) },
                onAllVaults: onAllVaults,
                onSearch: onSearch
            )
            .shown(tab == .dashboard)
            if let people {
                PeopleRoute(
                    viewModel: people,
                    initials: initials,
                    accountName: accountName,
                    onAccount: onAccount,
                    onSwitchVault: { onSwitchVault($0, .people) },
                    onAllVaults: onAllVaults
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
