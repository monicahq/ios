// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The Logs screens' states, as their view models produce them, to check by eye in light, dark and at
// the largest text size.

private enum Sample {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let account = AccountBadge(name: "Michael Scott", photo: nil)

    static let entries = [
        LogEntry(
            id: "4", author: "Michael Scott", action: "api_key_created", description: "Created the API key called Dundie awards bot",
            ipAddress: "192.168.1.24", createdAt: now.addingTimeInterval(-600)
        ),
        LogEntry(
            id: "3", author: "toby@dundermifflin.com", action: "contact_deleted", description: "Deleted the contact Jan Levinson",
            ipAddress: "2001:0db8:85a3:0000:0000:8a2e:0370:7334", createdAt: now.addingTimeInterval(-7200)
        ),
        LogEntry(
            id: "2", author: "The system", action: "reminder_sent", description: "Sent the reminder for Pam's birthday",
            ipAddress: nil, createdAt: now.addingTimeInterval(-86400)
        ),
        LogEntry(
            id: "1", author: "Michael Scott", action: "vault_created", description: "Created the vault Personal",
            ipAddress: "10.0.0.1", createdAt: now.addingTimeInterval(-86400 * 30)
        ),
    ]

    static let emails = [
        EmailSent(
            id: "5", subject: "A sign-in from a new place", emailAddress: "michael@dundermifflin.com", status: .delivered,
            sentAt: now.addingTimeInterval(-300)
        ),
        EmailSent(
            id: "4", subject: "Your sign-in link", emailAddress: "michael@dundermifflin.com", status: .sent,
            sentAt: now.addingTimeInterval(-3600)
        ),
        EmailSent(
            id: "3", subject: "Your sign-in link", emailAddress: "michael@dundermifflin.com", status: .bounced,
            sentAt: now.addingTimeInterval(-7200)
        ),
        EmailSent(
            id: "2", subject: "Reminder: Pam's birthday", emailAddress: "michael@dundermifflin.com", status: .complained,
            sentAt: now.addingTimeInterval(-86400)
        ),
        EmailSent(id: "1", subject: nil, emailAddress: "michael@dundermifflin.com", status: .delivered, sentAt: nil),
    ]

    static let copy = """
    Hello Michael

    Somebody signed in to your account from a device we have not seen before.

    Device iPhone
    Place Scranton & around

    If it was not you, change your password:
    Settings › Security
    """

    static func activity(total: Int = 60) -> PagedList<LogEntry> {
        PagedList().replacingFirst(page: entries, total: total, pageSize: entries.count)
    }

    static func state(_ change: (inout LogsUiState) -> Void = { _ in }) -> LogsUiState {
        var state = LogsUiState(activity: activity(), emails: KeptEmails(emails: emails, total: 7))
        change(&state)
        return state
    }
}

@MainActor
private func logs(_ state: LogsUiState) -> some View {
    NavigationStack {
        LogsScreen(
            state: state, account: Sample.account, onAccount: {}, onLoadMore: {}, onRetryMore: {}, onRetry: {},
            onRefresh: {}, onOpenEmail: { _ in }, onBrowseAllEmails: {}, now: Sample.now
        )
    }
}

@MainActor
private func emails(_ state: EmailsUiState) -> some View {
    NavigationStack {
        EmailsScreen(state: state, onLoadMore: {}, onRetryMore: {}, onRetry: {}, onRefresh: {}, onOpen: { _ in }, now: Sample.now)
    }
}

@MainActor
private func email(_ state: EmailUiState) -> some View {
    NavigationStack {
        EmailScreen(state: state, onRetry: {}, now: Sample.now)
    }
}

// MARK: Logs

#Preview("Ready") {
    logs(Sample.state())
}

#Preview("Ready, dark") {
    logs(Sample.state())
        .preferredColorScheme(.dark)
}

#Preview("Loading") {
    logs(LogsUiState())
}

#Preview("Failed") {
    logs(LogsUiState(activityError: .unreachable, emailsError: .unreachable))
}

#Preview("Loading more") {
    logs(Sample.state { $0.paging = PagingState(isLoadingMore: true) })
}

#Preview("More failed, dark") {
    logs(Sample.state { $0.paging = PagingState(moreFailed: .unavailable) })
        .preferredColorScheme(.dark)
}

#Preview("Offline copy") {
    logs(Sample.state { $0.staleSince = Sample.now.addingTimeInterval(-3600) })
}

#Preview("Empty") {
    logs(LogsUiState(
        activity: PagedList().replacingFirst(page: [], total: 0, pageSize: 50),
        emails: KeptEmails(emails: [], total: 0)
    ))
}

#Preview("Largest text, French") {
    logs(Sample.state { $0.activity = Sample.activity(total: 4) })
        .dynamicTypeSize(.accessibility5)
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Largest text, dark") {
    logs(Sample.state())
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}

// MARK: Every email

#Preview("Emails") {
    emails(EmailsUiState(list: PagedList().replacingFirst(page: Sample.emails, total: 30, pageSize: Sample.emails.count)))
}

#Preview("Emails, offline, dark") {
    emails(EmailsUiState(
        list: PagedList().replacingFirst(page: Sample.emails, total: 30, pageSize: Sample.emails.count),
        staleSince: Sample.now.addingTimeInterval(-3600)
    ))
    .preferredColorScheme(.dark)
}

#Preview("Emails, more failed") {
    emails(EmailsUiState(
        list: PagedList().replacingFirst(page: Sample.emails, total: 30, pageSize: Sample.emails.count),
        paging: PagingState(moreFailed: .unavailable)
    ))
}

// MARK: One email

#Preview("Email") {
    email(EmailUiState(email: Sample.emails[0], copy: .ready(Sample.copy)))
}

#Preview("Email, dark") {
    email(EmailUiState(email: Sample.emails[2], copy: .ready(Sample.copy)))
        .preferredColorScheme(.dark)
}

#Preview("Email, not kept") {
    email(EmailUiState(email: Sample.emails[4], copy: .notKept))
}

#Preview("Email, loading") {
    email(EmailUiState(email: Sample.emails[1]))
}

#Preview("Email, failed") {
    email(EmailUiState(email: Sample.emails[1], copy: .failed(.unreachable)))
}

#Preview("Email, offline copy, largest text") {
    email(EmailUiState(email: Sample.emails[0], copy: .ready(Sample.copy), staleSince: Sample.now.addingTimeInterval(-3600)))
        .dynamicTypeSize(.accessibility5)
}
