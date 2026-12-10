// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the end of a paged list shows. See `specs/019-account-logs/contracts/ui.md`.
enum LogsFooter: Equatable {
    /// More to load: a progress that asks for the next page when it appears.
    case idle
    case loading
    /// The next page failed: the message, and Try again.
    case failed(AuthError)
    /// The next page needs a connection: the line, and Try again.
    case offline
    /// Nothing more: no footer.
    case end
}

/// How far a paged list loads: what a page asked, its failure, and whether it shows the copy.
struct PagingState: Equatable {
    var isLoadingMore = false
    var moreFailed: AuthError?
    /// How many rows the last page added, for VoiceOver: ":count rows added", as on the web.
    var added: Int?

    /// The footer under `list`, offline when the page shows the copy or a page could not reach the
    /// instance.
    func footer(of list: PagedList<some Any>?, isStale: Bool) -> LogsFooter {
        guard let list, !list.isComplete else { return .end }
        if isLoadingMore {
            return .loading
        }
        if let moreFailed {
            return moreFailed.isConnectionProblem ? .offline : .failed(moreFailed)
        }
        return isStale ? .offline : .idle
    }
}

extension AuthError {
    /// The instance could not be reached at all, rather than answering wrong.
    var isConnectionProblem: Bool {
        self == .unreachable || self == .timeout
    }
}

/// Everything the Logs page shows: Activity and the most recent emails sent.
/// See `specs/019-account-logs/data-model.md`.
struct LogsUiState: Equatable {
    /// Nil before the first answer when none was kept.
    var activity: PagedList<LogEntry>?
    /// Nothing kept and the instance could not answer.
    var activityError: AuthError?
    var emails: KeptEmails?
    var emailsError: AuthError?
    /// Set when the page shows the copy because the instance cannot be reached.
    var staleSince: Date?
    var paging = PagingState()
    var isRefreshing = false

    var footer: LogsFooter {
        paging.footer(of: activity, isStale: staleSince != nil)
    }

    var showsActivityEmpty: Bool {
        activity?.items.isEmpty == true && activity?.isComplete == true
    }

    var showsEmailsEmpty: Bool {
        emails?.emails.isEmpty == true
    }

    /// Browse all emails, when the page holds only some of them.
    var showsBrowseAllEmails: Bool {
        (emails?.total ?? 0) > AccountLogsRepository.recentEmailCount
    }

    /// The page has nothing to show and nothing is on its way.
    var loadError: AuthError? {
        activity == nil && emails == nil ? activityError ?? emailsError : nil
    }

    var isLoading: Bool {
        activity == nil && emails == nil && loadError == nil
    }
}

/// Every email sent, a page at a time.
struct EmailsUiState: Equatable {
    var list: PagedList<EmailSent>?
    var loadError: AuthError?
    var staleSince: Date?
    var paging = PagingState()

    var footer: LogsFooter {
        paging.footer(of: list, isStale: staleSince != nil)
    }
}

/// One email, opened from a row.
struct EmailUiState: Equatable {
    enum Copy: Equatable {
        case loading
        case ready(String)
        /// The instance did not keep it (an old record).
        case notKept
        case failed(AuthError)
    }

    /// The row it was opened from, shown at once.
    var email: EmailSent
    var copy: Copy = .loading
    var staleSince: Date?

    /// The copy, or the fact it was not kept, is shown.
    var hasCopy: Bool {
        switch copy {
        case .ready, .notKept: true
        case .loading, .failed: false
        }
    }
}

// MARK: What a row says

/// The texts of a row of the Logs page, in `locale`'s language, for the screen and for VoiceOver.
enum LogsText {
    /// "2 hours ago".
    static func when(_ date: Date, now: Date, locale: Locale) -> String {
        relativeTime(date, now: now, locale: locale)
    }

    /// "21 December 2026 at 14:05", what VoiceOver reads in place of the relative time.
    static func exactMoment(_ date: Date, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .long, time: .shortened).locale(locale))
    }

    /// The address an entry came from, or the web's sentence when the application did it.
    static func address(of entry: LogEntry, locale: Locale) -> String {
        entry.ipAddress ?? localizedText("logs_no_address", locale: locale)
    }

    /// An entry as VoiceOver reads it: who, what, when exactly, from where. The action's key is not
    /// read, since the sentence says what happened.
    static func label(of entry: LogEntry, locale: Locale) -> String {
        [entry.author, entry.description, exactMoment(entry.createdAt, locale: locale), address(of: entry, locale: locale)]
            .joined(separator: ", ")
    }

    static func subject(of email: EmailSent, locale: Locale) -> String {
        email.subject ?? localizedText("logs_no_subject", locale: locale)
    }

    /// "To: michael@…".
    static func recipient(of email: EmailSent, locale: Locale) -> String {
        "\(localizedText("logs_to", locale: locale)) \(email.emailAddress)"
    }

    static func status(_ status: EmailDeliveryStatus, locale: Locale) -> String {
        localizedText(status.titleKey, locale: locale)
    }

    /// "Sent 2 hours ago"; nil when the instance did not keep the moment.
    static func sent(_ email: EmailSent, now: Date, locale: Locale) -> String? {
        email.sentAt.map { String(format: localizedText("logs_sent", locale: locale), locale: locale, when($0, now: now, locale: locale)) }
    }

    /// An email as VoiceOver reads it: subject, recipient, status, when it was sent, exactly.
    static func label(of email: EmailSent, locale: Locale) -> String {
        let sent = email.sentAt.map {
            String(format: localizedText("logs_sent", locale: locale), locale: locale, exactMoment($0, locale: locale))
        }
        return [subject(of: email, locale: locale), recipient(of: email, locale: locale), status(email.status, locale: locale), sent]
            .compactMap(\.self)
            .joined(separator: ", ")
    }
}

extension EmailDeliveryStatus {
    /// The web's word for it.
    var titleKey: String {
        switch self {
        case .delivered: "logs_status_delivered"
        case .sent: "logs_status_sent"
        case .bounced: "logs_status_bounced"
        case .complained: "logs_status_complained"
        }
    }

    /// Decorative: the word carries the meaning.
    var symbol: String {
        switch self {
        case .delivered: "checkmark.circle.fill"
        case .sent: "clock"
        case .bounced: "exclamationmark.triangle.fill"
        case .complained: "hand.raised.fill"
        }
    }
}
