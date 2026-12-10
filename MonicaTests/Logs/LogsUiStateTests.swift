// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What the Logs screens show for each state, and what their rows say.
struct LogsUiStateTests {
    private let english = Locale(identifier: "en")
    private let french = Locale(identifier: "fr")
    private let moment = Date(timeIntervalSince1970: 1_800_000_000)

    private func list(count: Int, total: Int) -> PagedList<LogEntry> {
        let entries = (0 ..< count).map {
            LogEntry(id: String($0), author: "A", action: "b", description: "C", ipAddress: nil, createdAt: moment)
        }
        return PagedList().replacingFirst(page: entries, total: total, pageSize: count)
    }

    // MARK: The footer

    @Test func `the footer follows the list and what the last page did`() {
        let more = list(count: 2, total: 5)
        let paging = PagingState()

        #expect(paging.footer(of: nil as PagedList<LogEntry>?, isStale: false) == .end)
        #expect(paging.footer(of: list(count: 2, total: 2), isStale: false) == .end)
        #expect(paging.footer(of: more, isStale: false) == .idle)
        #expect(paging.footer(of: more, isStale: true) == .offline)
        #expect(PagingState(isLoadingMore: true).footer(of: more, isStale: false) == .loading)
        #expect(PagingState(moreFailed: .unavailable).footer(of: more, isStale: false) == .failed(.unavailable))
        #expect(PagingState(moreFailed: .timeout).footer(of: more, isStale: false) == .offline)
        #expect(PagingState(moreFailed: .unreachable).footer(of: more, isStale: false) == .offline)
    }

    // MARK: The page

    @Test func `the page loads until something is shown or has failed`() {
        var state = LogsUiState()
        #expect(state.isLoading)
        #expect(state.loadError == nil)

        state.activityError = .unreachable
        state.emailsError = .unreachable
        #expect(!state.isLoading)
        #expect(state.loadError == .unreachable)

        state.emails = KeptEmails(emails: [], total: 0)
        #expect(state.loadError == nil)
        #expect(!state.isLoading)
    }

    @Test func `the empty states show only for an answer holding nothing`() {
        var state = LogsUiState()
        #expect(!state.showsActivityEmpty)
        #expect(!state.showsEmailsEmpty)

        state.activity = PagedList().replacingFirst(page: [], total: 0, pageSize: 50)
        state.emails = KeptEmails(emails: [], total: 0)
        #expect(state.showsActivityEmpty)
        #expect(state.showsEmailsEmpty)
    }

    @Test func `Browse all shows when the page holds only some of the emails`() {
        var state = LogsUiState()
        state.emails = KeptEmails(emails: [], total: 5)
        #expect(!state.showsBrowseAllEmails)

        state.emails = KeptEmails(emails: [], total: 6)
        #expect(state.showsBrowseAllEmails)
    }

    @Test func `an email shows its copy, or that it was not kept, once known`() {
        let email = EmailSent(id: "1", subject: nil, emailAddress: "a", status: .sent, sentAt: nil)

        #expect(!EmailUiState(email: email).hasCopy)
        #expect(!EmailUiState(email: email, copy: .failed(.unreachable)).hasCopy)
        #expect(EmailUiState(email: email, copy: .ready("x")).hasCopy)
        #expect(EmailUiState(email: email, copy: .notKept).hasCopy)
    }

    // MARK: What rows say

    @Test func `an entry reads whole, without its key, and the system's says it had no address`() {
        let person = LogEntry(
            id: "1", author: "Michael Scott", action: "api_key_created", description: "Created the API key",
            ipAddress: "192.168.1.24", createdAt: moment
        )
        let system = LogEntry(id: "2", author: "The system", action: "x", description: "Sent a reminder", ipAddress: nil, createdAt: moment)

        let label = LogsText.label(of: person, locale: english)
        #expect(label.hasPrefix("Michael Scott, Created the API key, "))
        #expect(label.hasSuffix(", 192.168.1.24"))
        #expect(label.contains(LogsText.exactMoment(moment, locale: english)))
        #expect(!label.contains("api_key_created"))
        #expect(LogsText.address(of: system, locale: english) == "No address, so this was the application itself")
        #expect(LogsText.address(of: system, locale: french) == "Aucune adresse, c’était donc l’application elle-même")
    }

    @Test func `when it happened reads relative on screen`() {
        #expect(LogsText.when(moment, now: moment.addingTimeInterval(7200), locale: english) == "2 hours ago")
        #expect(LogsText.when(moment, now: moment.addingTimeInterval(7200), locale: french) == "il y a 2 heures")
    }

    @Test func `an email reads its subject, recipient, status and when it was sent`() {
        let email = EmailSent(
            id: "1", subject: "Your sign-in link", emailAddress: "m@d.com", status: .bounced, sentAt: moment
        )
        let old = EmailSent(id: "2", subject: nil, emailAddress: "m@d.com", status: .complained, sentAt: nil)

        #expect(LogsText.sent(email, now: moment.addingTimeInterval(7200), locale: english) == "Sent 2 hours ago")
        #expect(LogsText.label(of: email, locale: english).hasPrefix("Your sign-in link, To: m@d.com, Bounced, Sent "))
        #expect(LogsText.label(of: old, locale: english) == "No subject, To: m@d.com, Marked as spam")
        #expect(LogsText.sent(old, now: moment, locale: english) == nil)
        #expect(LogsText.label(of: old, locale: french) == "Sans objet, À : m@d.com, Signalé comme indésirable")
    }

    @Test(arguments: [
        (EmailDeliveryStatus.delivered, "Delivered", "Distribué"),
        (.sent, "On its way", "En cours d’acheminement"),
        (.bounced, "Bounced", "Rejeté"),
        (.complained, "Marked as spam", "Signalé comme indésirable"),
    ])
    func `every status has its web word in both languages`(status: EmailDeliveryStatus, en: String, fr: String) {
        #expect(LogsText.status(status, locale: english) == en)
        #expect(LogsText.status(status, locale: french) == fr)
        #expect(!status.symbol.isEmpty)
    }
}
