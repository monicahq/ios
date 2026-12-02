import SwiftUI

/// Connects `DashboardScreen` to its `DashboardViewModel`.
struct DashboardRoute: View {
    @State var viewModel: DashboardViewModel
    let initials: String?
    let accountName: String
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void

    var body: some View {
        DashboardScreen(
            state: viewModel.state,
            initials: initials,
            accountName: accountName,
            onToggle: { viewModel.toggle($0) },
            onRetry: { kind in Task { await viewModel.retry(kind) } },
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onAccount: onAccount,
            onSwitchVault: onSwitchVault,
            onAllVaults: onAllVaults
        )
        .task { await viewModel.load() }
        // The photos of the faces shown, once they show; again when the sections change them.
        .task(id: viewModel.state.faceAddresses) { await viewModel.loadAvatars() }
    }
}

/// The dashboard of a vault: its sections under a floating top bar (account, vault menu, search)
/// and above a floating tab bar. Stateless. See `specs/006-vault-dashboard/contracts/ui.md`.
struct DashboardScreen: View {
    let state: DashboardUiState
    let initials: String?
    let accountName: String
    let onToggle: (DashboardSectionKind) -> Void
    let onRetry: (DashboardSectionKind) -> Void
    let onTryAgain: () -> Void
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    /// What relative days count from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale

    private var vault: Vault? {
        if case let .loaded(vault, _) = state.vault {
            vault
        } else {
            nil
        }
    }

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
                            onRetry: { onRetry(kind) }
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
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .safeAreaInset(edge: .bottom, spacing: 0) { DashboardTabBarView() }
        // The navigation bar is hidden: the escape gesture still leads back to the vaults.
        .accessibilityAction(.escape, onAllVaults)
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

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            accountButton
            Spacer(minLength: 0)
            vaultMenu
            Spacer(minLength: 0)
            Button {} label: {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: 44)
                    .floatingCircle()
            }
            .buttonStyle(FloatingButtonStyle())
            // Disabled until search exists in the app.
            .disabled(true)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityLabel(Text("dashboard_search"))
            .accessibilityShowsLargeContentViewer {
                Label {
                    Text("dashboard_search")
                } icon: {
                    Image(systemName: "magnifyingglass")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background {
            // Sections fade under the floating controls, as in the design.
            LinearGradient(
                stops: [.init(color: Color.groupedPage, location: 0.55), .init(color: Color.groupedPage.opacity(0), location: 1)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        }
    }

    private var accountButton: some View {
        Button(action: onAccount) {
            Group {
                if let initials {
                    // Capped as the system caps bar buttons: the Large Content Viewer shows it big.
                    Text(initials)
                        .font(.subheadline.weight(.semibold))
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                } else {
                    Image(systemName: "person.fill")
                        .font(.body)
                }
            }
            .foregroundStyle(Color.ink)
            .frame(width: 36, height: 36)
            .background(Color.hairline, in: Circle())
            .frame(width: 44, height: 44)
            .floatingCircle()
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("account_button"))
        .accessibilityValue(Text(accountName))
        .accessibilityShowsLargeContentViewer {
            Label {
                Text("account_button")
            } icon: {
                Image(systemName: "person.crop.circle")
            }
        }
    }

    private var vaultMenu: some View {
        Menu {
            Picker(selection: Binding(get: { vault?.id ?? "" }, set: { onSwitchVault($0) })) {
                ForEach(state.vaults) { vault in
                    Button {} label: {
                        Text(vault.name)
                        Text(vaultSubtitle(vault))
                    }
                    .tag(vault.id)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
            Section {
                Button(action: onAllVaults) {
                    Label {
                        Text("dashboard_all_vaults")
                    } icon: {
                        Image(systemName: "archivebox")
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                if let vault {
                    VaultSquare(vault: vault, size: 28)
                    Text(vault.name)
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                }
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 8)
            .padding(.trailing, 14)
            .frame(minHeight: 44)
            .floatingCapsule()
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(vaultMenuName)
        .accessibilityHint(Text("dashboard_switch_vault"))
        .accessibilityShowsLargeContentViewer {
            vaultMenuName
        }
    }

    /// The vault's name; until it is known, what the menu does.
    private var vaultMenuName: Text {
        if let vault {
            Text(vault.name)
        } else {
            Text("dashboard_switch_vault")
        }
    }

    private func vaultSubtitle(_ vault: Vault) -> String {
        let contacts = String(localized: "vault_contacts \(vault.contactCount)")
        return vault.isDefault ? "\(contacts) · \(String(localized: "vault_default"))" : contacts
    }
}
