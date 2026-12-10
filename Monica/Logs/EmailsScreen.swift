// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `EmailsScreen` to its `EmailsViewModel`.
struct EmailsRoute: View {
    @State var viewModel: EmailsViewModel
    let onOpen: (EmailSent) -> Void

    var body: some View {
        EmailsScreen(
            state: viewModel.state,
            onLoadMore: { Task { await viewModel.loadMore() } },
            onRetryMore: { Task { await viewModel.retryMore() } },
            onRetry: { Task { await viewModel.load() } },
            onRefresh: { await viewModel.load() },
            onOpen: onOpen
        )
        .task { await viewModel.appear() }
    }
}

/// Every email sent, most recent first, as the web's Emails sent page. Pushed from Logs. Stateless.
/// See `specs/019-account-logs/contracts/ui.md`.
struct EmailsScreen: View {
    let state: EmailsUiState
    let onLoadMore: () -> Void
    let onRetryMore: () -> Void
    let onRetry: () -> Void
    let onRefresh: () async -> Void
    let onOpen: (EmailSent) -> Void
    var now: Date = .now

    /// The description takes the focus when the list opens: the title is in the system bar.
    @AccessibilityFocusState private var isDescriptionFocused: Bool
    @State private var hasFocusedDescription = false
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if state.staleSince != nil {
                Section {
                    LogsStaleView(since: state.staleSince, onRetry: onRetryMore)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
            }
            Section {
                if let error = state.loadError {
                    VStack(alignment: .leading, spacing: 12) {
                        ErrorText(message: String(localized: error.message), withIcon: true)
                        Button("logs_retry", action: onRetry)
                            .buttonStyle(OutlinedButtonStyle())
                    }
                    .listRowBackground(Color.groupedCard)
                } else if let list = state.list {
                    if list.items.isEmpty {
                        LogsEmptyView(symbol: "envelope", title: "logs_emails_empty_title", message: "logs_emails_empty")
                            .listRowBackground(Color.groupedCard)
                    }
                    ForEach(list.items) { email in
                        EmailRowView(email: email, now: now) { onOpen(email) }
                            .listRowBackground(Color.groupedCard)
                    }
                    LogsFooterView(footer: state.footer, onLoadMore: onLoadMore, onRetry: onRetryMore)
                        .listRowBackground(Color.groupedCard)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .accessibilityLabel(Text("logs_loading"))
                        .listRowBackground(Color.clear)
                }
            } header: {
                Text("logs_all_emails_description")
                    .font(.footnote)
                    .foregroundStyle(Color.groupedMuted)
                    .textCase(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityRemoveTraits(.isHeader)
                    .accessibilityFocused($isDescriptionFocused)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.groupedPage)
        .refreshable { await onRefresh() }
        .navigationTitle(Text("logs_emails"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard !hasFocusedDescription else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            hasFocusedDescription = true
            isDescriptionFocused = true
        }
        .onChange(of: state.paging) { _, paging in
            LogsFooterView.announce(paging, locale: locale)
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
    }
}
