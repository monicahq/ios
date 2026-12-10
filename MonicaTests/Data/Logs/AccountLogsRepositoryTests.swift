// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Reading the account log and the emails sent, and what is kept of them for reading offline.
@MainActor
struct AccountLogsRepositoryTests {
    private let harness = Harness()

    private var repository: AccountLogsRepository {
        harness.logsRepository
    }

    private func path(of request: FakeMonica.Request?) -> String? {
        request.map { $0.url.path() + "?" + ($0.url.query() ?? "") }
    }

    // MARK: Activity

    @Test func `the first page of Activity is read and kept`() async throws {
        try await harness.signIn()
        let readAt = harness.clock.now

        let page = try await repository.activity(page: 1)

        #expect(page.items.count == 50)
        #expect(page.items.first?.id == "60")
        #expect(page.total == 60)
        #expect(path(of: harness.monica.requests.last)?.hasSuffix("/api/v1/logs?page=1&per_page=50") == true)
        #expect(repository.cachedActivity() == Cached(value: KeptActivity(entries: page.items, total: 60), updatedAt: readAt))
    }

    @Test func `a later page is read and not kept`() async throws {
        try await harness.signIn()
        let first = try await repository.activity(page: 1)

        let second = try await repository.activity(page: 2)

        #expect(second.items.map(\.id) == (1 ... 10).reversed().map(String.init))
        #expect(repository.cachedActivity()?.value.entries == first.items)
    }

    @Test func `nothing is kept before a session`() async throws {
        #expect(repository.cachedActivity() == nil)
        await #expect(throws: ApiError.failed(.sessionEnded)) { try await repository.activity(page: 1) }
    }

    // MARK: Emails sent

    @Test func `the recent emails are read and kept with their total`() async throws {
        try await harness.signIn()

        let recent = try await repository.recentEmails()

        #expect(recent.emails.map(\.id) == ["7", "6", "5", "4", "3"])
        #expect(recent.total == 7)
        #expect(recent.emails.allSatisfy { $0.body == nil })
        #expect(path(of: harness.monica.requests.last)?.hasSuffix("/api/v1/emails-sent?page=1&per_page=5") == true)
        #expect(repository.cachedRecentEmails()?.value == recent)
    }

    @Test func `a page of every email is not kept`() async throws {
        try await harness.signIn()

        let page = try await repository.emails(page: 2, pageSize: 3)

        #expect(page.items.map(\.id) == ["4", "3", "2"])
        #expect(page.total == 7)
        #expect(repository.cachedRecentEmails() == nil)
    }

    @Test func `an email read is kept with its copy`() async throws {
        try await harness.signIn()

        let email = try await repository.email(id: "6")

        #expect(email.body == "<p>Your link to sign in.</p>")
        #expect(repository.cachedEmail(id: "6")?.value == email)
        #expect(repository.cachedEmail(id: "5") == nil)
    }

    @Test func `past twenty copies, the one read least recently goes`() async throws {
        harness.monica.settings.accountLogs.emails = (1 ... 21).map {
            EmailSent(id: String($0), subject: "S", emailAddress: "a@b.c", status: .delivered, sentAt: nil, body: "<p>\($0)</p>")
        }
        try await harness.signIn()
        for id in 1 ... 20 {
            _ = try await repository.email(id: String(id))
            harness.clock.advance(by: 1)
        }
        // Reading the first again makes the second the oldest.
        _ = repository.cachedEmail(id: "1")
        harness.clock.advance(by: 1)

        _ = try await repository.email(id: "21")

        #expect(repository.cachedEmail(id: "1") != nil)
        #expect(repository.cachedEmail(id: "2") == nil)
        #expect(repository.cachedEmail(id: "21") != nil)
        #expect(repository.cachedEmail(id: "3") != nil)
    }

    @Test func `an email the instance no longer has is removed from the copy`() async throws {
        try await harness.signIn()
        _ = try await repository.email(id: "6")
        harness.monica.settings.accountLogs.emails.removeAll { $0.id == "6" }

        await #expect(throws: ApiError.notFound) { try await repository.email(id: "6") }

        #expect(repository.cachedEmail(id: "6") == nil)
    }

    @Test func `everything kept goes with the session`() async throws {
        try await harness.signIn()
        _ = try await repository.activity(page: 1)
        _ = try await repository.recentEmails()
        _ = try await repository.email(id: "7")

        await harness.sessionManager.logOut()

        #expect(repository.cachedActivity() == nil)
        #expect(repository.cachedRecentEmails() == nil)
        #expect(repository.cachedEmail(id: "7") == nil)
    }
}
