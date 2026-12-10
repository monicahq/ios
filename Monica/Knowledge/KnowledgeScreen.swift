// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `KnowledgeScreen` to its `KnowledgeViewModel`.
struct KnowledgeRoute: View {
    @State var viewModel: KnowledgeViewModel
    let account: AccountBadge
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    /// Opens a note, by its id and its title.
    var onOpenNote: (String, String) -> Void = { _, _ in }

    var body: some View {
        KnowledgeScreen(
            state: viewModel.state,
            account: account,
            onRefresh: { await viewModel.refresh() },
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onAccount: onAccount,
            onSwitchVault: onSwitchVault,
            onAllVaults: onAllVaults,
            onOpenNote: onOpenNote
        )
        .task { await viewModel.load() }
    }
}

/// A vault's Knowledge, as the web's Contents: the summary, then each folder in the vault's order with
/// its notes and lists, under the vault's floating top bar. Stateless. See
/// `specs/020-knowledge-folders-notes/contracts/ui.md`.
struct KnowledgeScreen: View {
    let state: KnowledgeUiState
    let account: AccountBadge
    var onRefresh: () async -> Void = {}
    var onTryAgain: () -> Void = {}
    var onAccount: () -> Void = {}
    var onSwitchVault: (String) -> Void = { _ in }
    var onAllVaults: () -> Void = {}
    var onOpenNote: (String, String) -> Void = { _, _ in }
    /// What "Edited 2 days ago" counts from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale

    var body: some View {
        List {
            Section {
                header
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            content
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .refreshable { await onRefresh() }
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
                EmptyView()
            }
        }
        .onChange(of: state.contents) { _, contents in
            switch contents {
            case .notFound: AccessibilityNotification.Announcement(String(localized: "vault_not_found")).post()
            case let .failed(error): AccessibilityNotification.Announcement(String(localized: error.message)).post()
            default: break
            }
        }
        .onChange(of: state.contents.staleSince == nil) {
            guard case .loaded = state.contents else { return }
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.contents.staleSince, now: .now, locale: locale)).post()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("dashboard_tab_knowledge")
                .font(.largeTitle.bold())
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            if case let .loaded(contents, _) = state.contents, !contents.isEmpty {
                Text(verbatim: KnowledgeText.summary(of: contents, locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
            }
            StaleNoticeView(since: state.contents.staleSince)
        }
        .padding(.bottom, 8)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        switch state.contents {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .accessibilityLabel(Text("knowledge_loading"))
        case .notFound:
            message("vault_not_found", button: "vault_back_to_list", action: onAllVaults)
        case let .failed(error):
            message(error.message, button: "vaults_try_again", action: onTryAgain)
        case let .loaded(contents, _):
            if contents.isEmpty {
                empty
            } else {
                ForEach(contents.folders) { folder in
                    Section {
                        if folder.documents.isEmpty {
                            Text("knowledge_folder_empty")
                                .font(.subheadline)
                                .foregroundStyle(Color.groupedMuted)
                                .frame(minHeight: 44, alignment: .leading)
                                .listRowBackground(Color.groupedCard)
                        }
                        ForEach(folder.documents) { document in
                            row(document)
                                .listRowBackground(Color.groupedCard)
                        }
                    } header: {
                        KnowledgeFolderHeaderView(folder: folder)
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ document: KnowledgeDocument) -> some View {
        if case let .note(id, title, _) = document {
            Button {
                onOpenNote(id, title)
            } label: {
                KnowledgeRowView(document: document, now: now)
            }
            .buttonStyle(.plain)
        } else {
            KnowledgeRowView(document: document, now: now)
                .accessibilityAddTraits(.isStaticText)
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "book")
                .font(.largeTitle)
                .foregroundStyle(Color.groupedMuted)
                .accessibilityHidden(true)
            Text("knowledge_empty_title")
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("knowledge_empty_text")
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .listRowBackground(Color.clear)
    }

    private func message(
        _ title: LocalizedStringResource, button: LocalizedStringResource, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
            Button(String(localized: button), action: action)
                .buttonStyle(OutlinedButtonStyle())
                .padding(.top, 12)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .listRowBackground(Color.clear)
    }
}
