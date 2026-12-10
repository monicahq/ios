// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// What the Logs page pushes.
enum LogsDestination: Hashable {
    case allEmails
    case email(EmailSent)
}

/// Connects `LogsScreen` to its `LogsViewModel`, and pushes the emails sent and one email.
struct LogsRoute: View {
    @State var viewModel: LogsViewModel
    let account: AccountBadge
    let onAccount: () -> Void
    let makeEmails: () -> EmailsViewModel
    let makeEmail: (EmailSent) -> EmailViewModel

    @State private var path: [LogsDestination] = []

    var body: some View {
        NavigationStack(path: $path) {
            LogsScreen(
                state: viewModel.state,
                account: account,
                onAccount: onAccount,
                onLoadMore: { Task { await viewModel.loadMore() } },
                onRetryMore: { Task { await viewModel.retryMore() } },
                onRetry: { Task { await viewModel.load() } },
                onRefresh: { await viewModel.refresh() },
                onOpenEmail: { path.append(.email($0)) },
                onBrowseAllEmails: { path.append(.allEmails) }
            )
            .task { await viewModel.appear() }
            .navigationDestination(for: LogsDestination.self) { destination in
                switch destination {
                case .allEmails:
                    EmailsRoute(viewModel: makeEmails(), onOpen: { path.append(.email($0)) })
                case let .email(email):
                    EmailRoute(viewModel: makeEmail(email))
                }
            }
        }
    }
}

/// The Logs settings page: Activity, then the emails sent, as the web's logs page. Stateless. See
/// `specs/019-account-logs/contracts/ui.md`.
struct LogsScreen: View {
    let state: LogsUiState
    let account: AccountBadge
    let onAccount: () -> Void
    let onLoadMore: () -> Void
    let onRetryMore: () -> Void
    let onRetry: () -> Void
    let onRefresh: () async -> Void
    let onOpenEmail: (EmailSent) -> Void
    let onBrowseAllEmails: () -> Void
    /// What the relative times count from: now, or a fixed date in previews.
    var now: Date = .now

    @AccessibilityFocusState private var isTitleFocused: Bool
    /// The title takes the focus when the page opens, not each time it shows again after an email.
    @State private var hasFocusedTitle = false
    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if let error = state.loadError {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ErrorText(message: String(localized: error.message), withIcon: true)
                        Button("logs_retry", action: onRetry)
                            .buttonStyle(OutlinedButtonStyle())
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if state.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel(Text("logs_loading"))
            } else {
                list
            }
        }
        .background(Color.groupedPage)
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        // The bar is the page's own, as on the other settings pages; the pushed screens show the
        // system's, whose back button reads this title.
        .navigationTitle(Text("settings_logs"))
        .toolbar(.hidden, for: .navigationBar)
        .task {
            guard !hasFocusedTitle else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            hasFocusedTitle = true
            isTitleFocused = true
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
        .onChange(of: state.paging) { _, paging in
            LogsFooterView.announce(paging, locale: locale)
        }
    }

    private var topBar: some View {
        HStack {
            AccountButton(account: account, action: onAccount)
            Spacer()
            Text("settings_logs")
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

    private var list: some View {
        List {
            if state.staleSince != nil {
                Section {
                    LogsStaleView(since: state.staleSince, onRetry: onRetryMore)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
            }
            activity
            emails
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .refreshable { await onRefresh() }
    }

    // MARK: Activity

    private var activity: some View {
        Section {
            if let error = state.activityError, state.activity == nil {
                LogsSectionErrorView(error: error, onRetry: onRetry)
                    .listRowBackground(Color.groupedCard)
            } else if state.showsActivityEmpty {
                LogsEmptyView(symbol: "clock.arrow.circlepath", title: "logs_activity_empty_title", message: "logs_activity_empty")
                    .listRowBackground(Color.groupedCard)
            } else if let activity = state.activity {
                ForEach(activity.items) { entry in
                    LogRowView(entry: entry, now: now)
                        .listRowBackground(Color.groupedCard)
                }
                LogsFooterView(footer: state.footer, onLoadMore: onLoadMore, onRetry: onRetryMore)
                    .listRowBackground(Color.groupedCard)
            }
        } header: {
            LogsSectionHeader(title: "logs_activity", description: "logs_activity_description")
        }
    }

    // MARK: Emails sent

    private var emails: some View {
        Section {
            if let error = state.emailsError, state.emails == nil {
                LogsSectionErrorView(error: error, onRetry: onRetry)
                    .listRowBackground(Color.groupedCard)
            } else if state.showsEmailsEmpty {
                LogsEmptyView(symbol: "envelope", title: "logs_emails_empty_title", message: "logs_emails_empty")
                    .listRowBackground(Color.groupedCard)
            } else if let emails = state.emails {
                ForEach(emails.emails) { email in
                    EmailRowView(email: email, now: now) { onOpenEmail(email) }
                        .listRowBackground(Color.groupedCard)
                }
                if state.showsBrowseAllEmails {
                    Button(action: onBrowseAllEmails) {
                        Text("logs_browse_all_emails")
                            .font(.body.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(Color.ink)
                    .listRowBackground(Color.groupedCard)
                }
            }
        } header: {
            LogsSectionHeader(title: "logs_emails", description: "logs_emails_description")
        }
    }
}

// MARK: Shared pieces

/// A section's title and the web's description under it.
struct LogsSectionHeader: View {
    let title: LocalizedStringKey
    let description: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text(description)
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityRemoveTraits(.isHeader)
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

/// The "not up to date" line, with Try again: an alternative to pull to refresh.
struct LogsStaleView: View {
    let since: Date?
    let onRetry: () -> Void

    var body: some View {
        if since != nil {
            VStack(alignment: .leading, spacing: 8) {
                StaleNoticeView(since: since)
                Button("logs_retry", action: onRetry)
                    .buttonStyle(OutlinedButtonStyle())
            }
        }
    }
}

/// A section that could not be read, with Try again.
struct LogsSectionErrorView: View {
    let error: AuthError
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ErrorText(message: String(localized: error.message), withIcon: true)
            Button("logs_retry", action: onRetry)
                .buttonStyle(OutlinedButtonStyle())
        }
        .padding(.vertical, 4)
    }
}

/// What stands in a section that holds nothing, as the web's empty states.
struct LogsEmptyView: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.groupedMuted)
                .accessibilityHidden(true)
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }
}

/// The end of a paged list: Load more, what is loading, why more cannot come, or nothing.
struct LogsFooterView: View {
    let footer: LogsFooter
    let onLoadMore: () -> Void
    let onRetry: () -> Void

    var body: some View {
        switch footer {
        case .idle:
            Button(action: onLoadMore) {
                Text("logs_load_more")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(Color.ink)
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                    .accessibilityHidden(true)
                Text("logs_loading")
                    .foregroundStyle(Color.groupedMuted)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityElement(children: .combine)
        case let .failed(error):
            retry(message: Text(error.message))
        case .offline:
            retry(message: Text("logs_more_offline"))
        case .end:
            EmptyView()
        }
    }

    private func retry(message: Text) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            message
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button("logs_retry", action: onRetry)
                .buttonStyle(OutlinedButtonStyle())
        }
        .padding(.vertical, 4)
    }

    /// Says what a page did: ":count rows added", or why it failed.
    static func announce(_ paging: PagingState, locale: Locale) {
        if let added = paging.added, added > 0 {
            AccessibilityNotification.Announcement(String(localized: "logs_rows_added \(added)")).post()
        } else if let failure = paging.moreFailed {
            let text = failure.isConnectionProblem ? localizedText("logs_more_offline", locale: locale) : String(localized: failure.message)
            AccessibilityNotification.Announcement(text).post()
        }
    }
}
