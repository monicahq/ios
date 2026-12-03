import SwiftUI

/// The floating top bar of a vault's screens: the account button, the vault's name opening the menu
/// of vaults, and one round button on the right (search on the dashboard, more actions on People).
/// Stateless. See `specs/007-contacts-list/research.md`, R9.
struct VaultTopBarView<Trailing: View>: View {
    /// The vault shown; nil until it is known.
    let vault: Vault?
    /// The vaults of the menu, in the list's order.
    let vaults: [Vault]
    let initials: String?
    let accountName: String
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 8) {
            accountButton
            Spacer(minLength: 0)
            vaultMenu
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background {
            // What scrolls fades under the floating controls, as in the design.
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
                ForEach(vaults) { vault in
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

/// A round button of the top bar. Without an action, its feature does not exist in the app yet: it
/// is shown dimmed, and read "dimmed" by VoiceOver.
struct VaultTopBarButton: View {
    let symbol: String
    let label: LocalizedStringResource
    var action: (() -> Void)?

    var body: some View {
        Button {
            action?()
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.medium))
                .foregroundStyle(Color.ink)
                .frame(width: 44, height: 44)
                .floatingCircle()
        }
        .buttonStyle(FloatingButtonStyle())
        // Disabled until the feature behind it exists in the app.
        .disabled(action == nil)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(Text(label))
        .accessibilityShowsLargeContentViewer {
            Label {
                Text(label)
            } icon: {
                Image(systemName: symbol)
            }
        }
    }
}
