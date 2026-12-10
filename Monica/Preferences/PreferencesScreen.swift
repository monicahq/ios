// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `PreferencesScreen` to its `PreferencesViewModel`.
struct PreferencesRoute: View {
    @State var viewModel: PreferencesViewModel
    let account: AccountBadge
    let onAccount: () -> Void

    var body: some View {
        PreferencesScreen(
            state: viewModel.state,
            account: account,
            onAccount: onAccount,
            onOpenSheet: { viewModel.openSheet($0) },
            onCloseSheet: { viewModel.closeSheet() },
            onChoose: { change in Task { await viewModel.choose(change) } },
            onSetVaultList: { shown in Task { await viewModel.setVaultList(shown) } },
            onQuery: { viewModel.change(query: $0) },
            onPickZone: { zone in Task { await viewModel.pick(zone) } },
            onUseDevice: { Task { await viewModel.useDevice() } },
            onOpenHelp: { viewModel.openHelp($0) },
            onCloseHelp: { viewModel.closeHelp() },
            onDismissFailure: { viewModel.dismissFailure() },
            onRetry: { Task { await viewModel.load() } }
        )
        .task { await viewModel.load() }
    }
}

/// The Preferences settings page: the language and formats, the list of vaults and the time zone, as
/// the web's preferences page. Stateless. See `specs/018-account-preferences/contracts/ui.md`.
struct PreferencesScreen: View {
    let state: PreferencesUiState
    let account: AccountBadge
    let onAccount: () -> Void
    let onOpenSheet: (PreferenceSheet) -> Void
    let onCloseSheet: () -> Void
    let onChoose: (PreferencesChange) -> Void
    let onSetVaultList: (Bool) -> Void
    let onQuery: (String) -> Void
    let onPickZone: (TimeZoneEntry) -> Void
    let onUseDevice: () -> Void
    let onOpenHelp: (PreferenceHelp) -> Void
    let onCloseHelp: () -> Void
    let onDismissFailure: () -> Void
    let onRetry: () -> Void

    @AccessibilityFocusState private var isTitleFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StaleNoticeView(since: state.staleSince)
                if state.preferences != nil {
                    Text("preferences_note")
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    formatsCard
                    vaultsCard
                    PreferencesTimezoneView(
                        state: state,
                        onQuery: onQuery,
                        onPickZone: onPickZone,
                        onUseDevice: onUseDevice,
                        onHelp: { onOpenHelp(.timezone) },
                        onDismissFailure: onDismissFailure
                    )
                } else if let error = state.loadError {
                    VStack(alignment: .leading, spacing: 12) {
                        ErrorText(message: String(localized: error.message), withIcon: true)
                        Button("preferences_retry", action: onRetry)
                            .buttonStyle(OutlinedButtonStyle())
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                        .accessibilityLabel(Text("preferences_loading"))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.groupedPage)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isTitleFocused = true
        }
        .onChange(of: state.notice) {
            if let notice = state.notice {
                announce(notice.text, afterSheet: notice.section == .formats)
            }
        }
        .onChange(of: state.failure) { _, failure in
            if let failure {
                announce(failureText(failure.failure), afterSheet: failure.section == .formats)
            }
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
        .sheet(item: Binding(get: { state.sheet }, set: {
            if $0 == nil {
                onCloseSheet()
            }
        })) { sheet in
            PreferencesChoiceSheetView(
                title: sheet.sheetTitle,
                options: state.options(for: sheet, now: .now),
                onChoose: onChoose,
                onCancel: onCloseSheet
            )
        }
        .alert(
            state.help?.title ?? "",
            isPresented: Binding(get: { state.help != nil }, set: {
                if !$0 {
                    onCloseHelp()
                }
            })
        ) {
            Button("preferences_ok", action: onCloseHelp)
        } message: {
            Text(state.help?.message ?? "")
        }
    }

    /// A change of the formats follows the closing of a sheet: said at once, VoiceOver would drop it
    /// while it moves back to the page.
    private func announce(_ message: String, afterSheet: Bool) {
        if afterSheet {
            announceAfterTransition(message)
        } else {
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private var topBar: some View {
        HStack {
            AccountButton(account: account, action: onAccount)
            Spacer()
            Text("settings_preferences")
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Color.groupedPage.ignoresSafeArea(edges: .top))
    }

    // MARK: Language and formats

    private var formatsCard: some View {
        PreferencesCardView(title: "preferences_formats", isRunning: state.running == .formats) {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(PreferenceSheet.allCases) { sheet in
                        if sheet != .language {
                            Divider()
                        }
                        row(sheet, now: context.date)
                    }
                    Divider()
                    Text(state.preview(at: context.date))
                        .font(.subheadline)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                }
            }
            if let block = state.formatsBlock ?? state.block(of: .language) {
                PreferencesBlockView(block: block)
            }
            PreferencesMessagesView(state: state, section: .formats, onDismissFailure: onDismissFailure)
        }
    }

    private func row(_ sheet: PreferenceSheet, now: Date) -> some View {
        Button { onOpenSheet(sheet) } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(sheet.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.ink)
                    value(of: sheet, now: now)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    Text(sheet.description)
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if state.canOpen(sheet) {
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.groupedMuted)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        // Not faded while disabled: the values stay readable, the reason is said under the group.
        .buttonStyle(PreferenceRowButtonStyle())
        .disabled(!state.canOpen(sheet))
        .accessibilityHint(state.block(of: sheet).map { Text($0.text) } ?? Text(verbatim: ""))
    }

    /// The current value, the language's name read in its own language.
    private func value(of sheet: PreferenceSheet, now: Date) -> Text {
        var text = AttributedString(state.value(of: sheet, now: now))
        if sheet == .language {
            text.languageIdentifier = state.languageCode.replacingOccurrences(of: "_", with: "-")
        }
        return Text(text)
    }

    // MARK: Vaults

    private var vaultsCard: some View {
        PreferencesCardView(
            title: "preferences_vaults",
            isRunning: state.running == .vaultList,
            help: ("preferences_vault_list_help_label", { onOpenHelp(.vaultList) })
        ) {
            Toggle(isOn: Binding(
                get: { state.preferences?.showsVaultList ?? true },
                set: { onSetVaultList($0) }
            )) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("preferences_vault_list")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.ink)
                    Text("preferences_vault_list_description")
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .disabled(!state.canChangeVaultList)
            .accessibilityHint(state.onlineBlock.map { Text($0.text) } ?? Text(verbatim: ""))
            if let block = state.onlineBlock {
                PreferencesBlockView(block: block)
            }
            PreferencesMessagesView(state: state, section: .vaultList, onDismissFailure: onDismissFailure)
        }
    }
}

// MARK: - Shared pieces

/// A row that darkens while pressed, and keeps its colours while disabled.
struct PreferenceRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A group of the page: its heading, a spinner while it sends, an optional help button, then its
/// content.
struct PreferencesCardView<Content: View>: View {
    let title: LocalizedStringResource
    let isRunning: Bool
    var help: (label: LocalizedStringResource, action: () -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                if isRunning {
                    ProgressView()
                        .tint(Color.ink)
                        .accessibilityLabel(Text("preferences_sending"))
                }
                Spacer(minLength: 0)
                if let help {
                    Button(action: help.action) {
                        Image(systemName: "info.circle")
                            .font(.body)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .foregroundStyle(Color.ink)
                    .accessibilityLabel(Text(help.label))
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Why a group cannot be changed now.
struct PreferencesBlockView: View {
    let block: PreferencesBlock

    var body: some View {
        Text(block.text)
            .font(.footnote)
            .foregroundStyle(Color.groupedMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// What a change of the group did: saved, or why not.
struct PreferencesMessagesView: View {
    let state: PreferencesUiState
    let section: PreferencesSection
    let onDismissFailure: () -> Void

    var body: some View {
        if let notice = state.notice(of: section) {
            Label {
                Text(notice.text)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "checkmark.circle")
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color.ink)
        }
        ProfileFailureView(failure: state.failure(of: section), onDismiss: onDismissFailure)
    }
}
