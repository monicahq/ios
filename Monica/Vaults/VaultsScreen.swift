// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// All the vaults of the account, as cards. Stateless.
struct VaultsScreen: View {
    let state: VaultsUiState
    let account: AccountBadge
    let onVaultTap: (String) -> Void
    let onNewVault: () -> Void
    let onRefresh: () async -> Void
    let onTryAgain: () -> Void
    let onDismissRefreshMessage: () -> Void
    let onAccount: () -> Void
    /// What the opened lines are relative to: now, or a fixed date in previews.
    var now: Date = .now

    @AccessibilityFocusState private var isTitleFocused: Bool
    /// The title takes VoiceOver's focus once, when the list replaces the welcome screen, not each
    /// time the person comes back from a vault.
    @State private var didFocusTitle = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale

    private var vaults: [Vault]? {
        if case let .loaded(vaults) = state.content, !vaults.isEmpty {
            vaults
        } else {
            nil
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("vaults_title")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($isTitleFocused)
                        .accessibilityAction(named: Text("vaults_refresh")) { Task { await onRefresh() } }
                        .padding(.horizontal, 4)
                        .fixedSize(horizontal: false, vertical: true)
                    StaleNoticeView(since: state.staleSince)
                        .padding(.horizontal, 4)
                    content(minHeight: geometry.size.height * 0.6)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .refreshable { await onRefresh() }
        }
        .background(Color.groupedPage)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if vaults != nil {
                newVaultButton
            }
        }
        // Shown in place of the welcome screen once signed in: VoiceOver starts on the title, once
        // the browser sheet has handed focus back.
        .task {
            guard !didFocusTitle else { return }
            didFocusTitle = true
            try? await Task.sleep(for: .milliseconds(300))
            isTitleFocused = true
        }
        // One announcement when a reload fails offline: a second one would cut the first off.
        .onChange(of: state.refreshFailed) {
            if state.refreshFailed {
                let failed = String(localized: "vaults_refresh_failed")
                let text = state.staleSince.map { staleAnnouncement(since: $0, prefix: failed, now: .now, locale: locale) } ?? failed
                AccessibilityNotification.Announcement(text).post()
            }
        }
        .onChange(of: state.staleSince == nil) {
            guard !state.refreshFailed else { return }
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
        .onChange(of: state.content) {
            if case let .failed(error) = state.content {
                AccessibilityNotification.Announcement(String(localized: error.message)).post()
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            AccountButton(account: account, action: onAccount)
            Spacer()
            Image(.logo)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 25)
                .accessibilityHidden(true)
            Spacer()
            Color.clear.frame(width: 44, height: 44)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background {
            // Cards fade under the floating controls, as in the design.
            LinearGradient(
                stops: [.init(color: Color.groupedPage, location: 0.55), .init(color: Color.groupedPage.opacity(0), location: 1)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        }
    }

    private var newVaultButton: some View {
        Button(action: onNewVault) {
            Label("vaults_new", systemImage: "plus")
                .font(.headline)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .frame(minHeight: 52)
        }
        .floatingPrimaryButton()
        .padding(.bottom, 8)
    }

    // MARK: Content

    @ViewBuilder
    private func content(minHeight: CGFloat) -> some View {
        switch state.content {
        case .loading:
            ProgressView {
                Text("vaults_loading")
                    .foregroundStyle(Color.groupedMuted)
            }
            .frame(maxWidth: .infinity, minHeight: minHeight)
        case let .failed(error):
            VStack(spacing: 20) {
                Text(error.message)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("vaults_try_again", action: onTryAgain)
                    .buttonStyle(OutlinedButtonStyle())
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: minHeight)
        case let .loaded(vaults) where vaults.isEmpty:
            emptyState
                .frame(maxWidth: .infinity, minHeight: minHeight)
        case let .loaded(vaults):
            if state.refreshFailed {
                refreshMessage
            }
            LazyVStack(spacing: 16) {
                ForEach(vaults) { vault in
                    VaultCardView(
                        vault: vault,
                        card: VaultCard(vault: vault, now: now, locale: locale),
                        avatars: state.avatars,
                        isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
                    ) {
                        onVaultTap(vault.id)
                    }
                    .accessibilityAction(named: Text("vaults_refresh")) { Task { await onRefresh() } }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            Image(systemName: "archivebox")
                .font(.title)
                .foregroundStyle(Color.groupedMuted)
                .frame(width: 64, height: 64)
                .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("vaults_empty_title")
                    .font(.title2.bold())
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("vaults_empty_body")
                    .font(.body)
                    .foregroundStyle(Color.groupedMuted)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            Button(action: onNewVault) {
                Label("vaults_new", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
    }

    private var refreshMessage: some View {
        let buttons = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "exclamationmark.circle")
                    .accessibilityHidden(true)
                Text("vaults_refresh_failed")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)
            // Trying again without the pull gesture, for whoever cannot drag.
            buttons {
                Button("vaults_try_again") { Task { await onRefresh() } }
                    .buttonStyle(TextButtonStyle())
                Button("vaults_dismiss", action: onDismissRefreshMessage)
                    .buttonStyle(TextButtonStyle())
            }
            .padding(.leading, -12)
        }
        .font(.subheadline)
        .foregroundStyle(Color.ink)
        .padding(.leading, 16)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
