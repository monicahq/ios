// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The settings menu: a panel from the leading edge over the signed-in screens, as in the design. Who
/// is signed in, the web's settings in their four groups (only those with a screen can be opened),
/// the instance and Log out. Stateless; `VaultsRoute` shows it with the dimmed layer
/// (`SettingsMenuScrim`) behind. See `specs/017-settings-menu-profile/contracts/ui.md` and
/// `research.md`, R1.
struct SettingsMenuView: View {
    let state: AccountUiState
    let onClose: () -> Void
    let onOpen: (SettingsPage) -> Void
    let onBackToVaults: () -> Void
    let onLogOut: () -> Void
    let onConfirmLogOut: () -> Void
    let onCancelLogOut: () -> Void
    let onOpenInstanceSheet: () -> Void
    let onDraftChange: (String) -> Void
    let onResetDraft: () -> Void
    let onDismissInstanceSheet: () -> Void
    let onSaveInstance: () -> Void
    let certificate: CertificateActions
    let onConfirmSwitch: (String) -> Void
    let onCancelSwitch: () -> Void

    /// The panel's width: the design's 310 points, leaving at least 80 points of the screen behind.
    static func width(in available: CGFloat) -> CGFloat {
        max(min(310, available - 80), 240)
    }

    @AccessibilityFocusState private var isHeaderFocused: Bool
    @GestureState private var dragOffset: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().overlay(Color.hairline)
                if state.page != nil {
                    backToVaults
                }
                ForEach(SettingsGroup.all) { group in
                    groupView(group)
                }
                Divider().overlay(Color.hairline)
                    .padding(.top, 8)
                footer
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.groupedCard.ignoresSafeArea())
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.hairline).frame(width: 1).ignoresSafeArea()
        }
        .offset(x: min(0, dragOffset))
        // Dragged toward the leading edge, it closes; the dimmed layer and the escape gesture do too.
        .gesture(
            DragGesture(minimumDistance: 20)
                .updating($dragOffset) { value, offset, _ in offset = value.translation.width }
                .onEnded { value in
                    if value.translation.width < -60 {
                        onClose()
                    }
                }
        )
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isHeaderFocused = true
        }
        .onChange(of: state.message) {
            if let message = state.message {
                AccessibilityNotification.Announcement(String(localized: message.message)).post()
            }
        }
        .alert(
            "log_out_title",
            isPresented: Binding(get: { state.isConfirmingLogout }, set: {
                if !$0 {
                    onCancelLogOut()
                }
            })
        ) {
            Button("account_log_out", role: .destructive, action: onConfirmLogOut)
            Button("instance_sheet_cancel", role: .cancel, action: onCancelLogOut)
        } message: {
            Text("log_out_message")
        }
        .alert(
            "instance_switch_title",
            isPresented: Binding(get: { state.confirmSwitchTo != nil }, set: {
                if !$0 {
                    onCancelSwitch()
                }
            })
        ) {
            Button("instance_switch_confirm", role: .destructive) {
                if let url = state.confirmSwitchTo {
                    onConfirmSwitch(url)
                }
            }
            Button("instance_sheet_cancel", role: .cancel, action: onCancelSwitch)
        } message: {
            Text(String(format: String(localized: "instance_switch_message"), instanceHost(state.instanceURL)))
        }
        .sheet(isPresented: Binding(
            get: { state.sheet != nil },
            set: {
                if !$0, state.sheet != nil {
                    onDismissInstanceSheet()
                }
            }
        )) {
            if let sheet = state.sheet {
                InstanceSheetView(
                    state: sheet,
                    onDraftChange: onDraftChange,
                    onReset: onResetDraft,
                    onDismiss: onDismissInstanceSheet,
                    onSave: onSaveInstance,
                    certificate: certificate
                )
            }
        }
    }

    // MARK: Who is signed in

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            AccountPicture(initials: state.initials, photo: state.photo, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.name.isEmpty ? String(localized: "account_button") : state.name)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !state.email.isEmpty {
                    Text(verbatim: state.email)
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($isHeaderFocused)
    }

    private var backToVaults: some View {
        Button(action: onBackToVaults) {
            Label("settings_back_to_vaults", systemImage: "chevron.backward")
                .font(.body.weight(.medium))
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .padding(.top, 8)
    }

    // MARK: The settings

    private func groupView(_ group: SettingsGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(group.title)
                .font(.caption.weight(.medium))
                .textCase(.uppercase)
                .foregroundStyle(Color.groupedMuted)
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            ForEach(group.items) { item in
                itemRow(item)
            }
        }
        .padding(.horizontal, 8)
    }

    private func itemRow(_ item: SettingsItem) -> some View {
        let isCurrent = item.page != nil && item.page == state.page
        return Button {
            if let page = item.page {
                onOpen(page)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.symbol)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .fixedSize(horizontal: false, vertical: true)
                    if !item.isAvailable {
                        Text("settings_not_available")
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .font(.body.weight(isCurrent ? .semibold : .regular))
            .foregroundStyle(item.isAvailable ? Color.ink : Color.groupedMuted)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(isCurrent ? Color.groupedPage : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                if isCurrent {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.hairline, lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!item.isAvailable)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    // MARK: The instance and Log out

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpenInstanceSheet) {
                HStack(spacing: 8) {
                    Image(systemName: "server.rack")
                        .accessibilityHidden(true)
                    Text(String(format: String(localized: "account_connected"), instanceHost(state.instanceURL)))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("welcome_instance_settings"))
            if let message = state.message {
                Label {
                    Text(message.message)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            }
            Button("account_log_out", action: onLogOut)
                .buttonStyle(OutlinedButtonStyle())
        }
        .padding(20)
    }
}

/// The screen behind the settings menu, dimmed; tapping it closes the menu.
struct SettingsMenuScrim: View {
    let onClose: () -> Void

    var body: some View {
        Button(action: onClose) {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("settings_close_menu"))
    }
}

@MainActor
private func menuPreview(_ state: AccountUiState) -> some View {
    GeometryReader { geometry in
        ZStack(alignment: .leading) {
            Color.groupedPage.ignoresSafeArea()
            SettingsMenuScrim {}
            SettingsMenuView(
                state: state, onClose: {}, onOpen: { _ in }, onBackToVaults: {},
                onLogOut: {}, onConfirmLogOut: {}, onCancelLogOut: {}, onOpenInstanceSheet: {},
                onDraftChange: { _ in }, onResetDraft: {}, onDismissInstanceSheet: {}, onSaveInstance: {}, certificate: .inert,
                onConfirmSwitch: { _ in }, onCancelSwitch: {}
            )
            .frame(width: SettingsMenuView.width(in: geometry.size.width))
        }
    }
}

#Preview("From the vaults") {
    menuPreview(AccountUiState(name: "Regis Freyd", instanceURL: defaultInstanceURL, email: "regis@example.com", isMenuOpen: true))
}

#Preview("On Profile, dark") {
    menuPreview(AccountUiState(
        name: "Regis Freyd", instanceURL: defaultInstanceURL, email: "regis@example.com", isMenuOpen: true, page: .profile
    ))
    .preferredColorScheme(.dark)
}

#Preview("Offline, largest text") {
    menuPreview(AccountUiState(name: "Regis Freyd", instanceURL: defaultInstanceURL, email: "regis@example.com", message: .unreachable))
        .dynamicTypeSize(.accessibility3)
}
