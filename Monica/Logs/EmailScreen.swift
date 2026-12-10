// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `EmailScreen` to its `EmailViewModel`.
struct EmailRoute: View {
    @State var viewModel: EmailViewModel

    var body: some View {
        EmailScreen(state: viewModel.state, onRetry: { Task { await viewModel.load() } })
            .task { await viewModel.load() }
    }
}

/// One email sent: who it went to, where it got to, when, and the copy as text, as the web shows it
/// when a row is opened. No web view: the copy is plain text, with no link. Stateless. See
/// `specs/019-account-logs/contracts/ui.md`.
struct EmailScreen: View {
    let state: EmailUiState
    let onRetry: () -> Void
    var now: Date = .now

    @AccessibilityFocusState private var isSubjectFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                StaleNoticeView(since: state.staleSince)
                details
                Divider().overlay(Color.hairline)
                Text("logs_links_removed")
                    .font(.footnote.italic())
                    .foregroundStyle(Color.groupedMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                copy
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(16)
        }
        .background(Color.groupedPage)
        .navigationTitle(Text(verbatim: LogsText.subject(of: state.email, locale: locale)))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            try? await Task.sleep(for: .milliseconds(300))
            isSubjectFocused = true
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: LogsText.subject(of: state.email, locale: locale))
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isSubjectFocused)
            Text(verbatim: LogsText.recipient(of: state.email, locale: locale))
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
            EmailStatusLine(status: state.email.status, sent: LogsText.sent(state.email, now: now, locale: locale))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: statusLabel))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// "Delivered, Sent 21 December 2026 at 14:05": the status with its moment, read together.
    private var statusLabel: String {
        let sent = state.email.sentAt.map {
            String(format: localizedText("logs_sent", locale: locale), locale: locale, LogsText.exactMoment($0, locale: locale))
        }
        return [LogsText.status(state.email.status, locale: locale), sent].compactMap(\.self).joined(separator: ", ")
    }

    @ViewBuilder private var copy: some View {
        switch state.copy {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 80)
                .accessibilityLabel(Text("logs_loading"))
        case let .ready(text):
            Text(verbatim: text)
                .font(.body)
                .foregroundStyle(Color.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        case .notKept:
            Text("logs_copy_not_kept")
                .font(.body)
                .foregroundStyle(Color.groupedMuted)
        case let .failed(error):
            VStack(alignment: .leading, spacing: 12) {
                ErrorText(message: String(localized: error.message), withIcon: true)
                Button("logs_retry", action: onRetry)
                    .buttonStyle(OutlinedButtonStyle())
            }
        }
    }
}
