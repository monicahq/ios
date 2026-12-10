// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `DashboardScreen` to its `DashboardViewModel`.
struct DashboardRoute: View {
    @State var viewModel: DashboardViewModel
    let account: AccountBadge
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    let onSearch: () -> Void
    let onOpenContact: (String) -> Void

    var body: some View {
        DashboardScreen(
            state: viewModel.state,
            account: account,
            onToggle: { viewModel.toggle($0) },
            onRetry: { kind in Task { await viewModel.retry(kind) } },
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onAccount: onAccount,
            onSwitchVault: onSwitchVault,
            onAllVaults: onAllVaults,
            onSearch: onSearch,
            onOpenContact: onOpenContact
        )
        // Again each time the vault shows, also back from a contact's page: Recently viewed then
        // lists the visit the instance recorded.
        .task { await viewModel.load() }
        // The photos of the faces shown, once they show; again when the sections change them.
        .task(id: viewModel.state.faceAddresses) { await viewModel.loadAvatars() }
    }
}

/// The dashboard of a vault: its sections under a floating top bar (account, vault menu, search)
/// and above a floating tab bar. Stateless. See `specs/006-vault-dashboard/contracts/ui.md`.
struct DashboardScreen: View {
    let state: DashboardUiState
    let account: AccountBadge
    let onToggle: (DashboardSectionKind) -> Void
    let onRetry: (DashboardSectionKind) -> Void
    let onTryAgain: () -> Void
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    let onSearch: () -> Void
    /// Opens the page of a person of Favourite people or Recently viewed.
    var onOpenContact: (String) -> Void = { _ in }
    /// What relative days count from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch state.vault {
                case .notFound:
                    message("vault_not_found", button: "vault_back_to_list", action: onAllVaults)
                case let .failed(error):
                    message(error.message, button: "vaults_try_again", action: onTryAgain)
                case .loading, .loaded:
                    Text("dashboard_title")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                    StaleNoticeView(since: state.staleSince)
                        .padding(.horizontal, 4)
                    ForEach(state.shownSections, id: \.self) { kind in
                        DashboardSectionView(
                            kind: kind,
                            section: state.sections[kind] ?? .loading,
                            isFolded: state.isFolded(kind),
                            face: { state.face(of: $0, in: kind) },
                            avatars: state.avatars,
                            today: Day(now, calendar: .current),
                            onToggle: { onToggle(kind) },
                            onRetry: { onRetry(kind) },
                            onOpen: onOpenContact
                        )
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.groupedPage)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            VaultTopBarView(
                vault: state.vault.vault,
                vaults: state.vaults,
                account: account,
                onAccount: onAccount,
                onSwitchVault: onSwitchVault,
                onAllVaults: onAllVaults
            ) {
                VaultTopBarButton(symbol: "magnifyingglass", label: "dashboard_search", action: onSearch)
            }
        }
        .onChange(of: state.vault) { old, new in
            switch new {
            case .notFound: AccessibilityNotification.Announcement(String(localized: "vault_not_found")).post()
            case let .failed(error): AccessibilityNotification.Announcement(String(localized: error.message)).post()
            case .loading, .loaded: _ = old
            }
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
    }

    private func message(_ text: LocalizedStringResource, button: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        VStack(spacing: 20) {
            Text(text)
                .font(.body)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(String(localized: button), action: action)
                .buttonStyle(OutlinedButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }
}
