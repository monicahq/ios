// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Every email sent, a page at a time, and one email opened.
@MainActor
struct EmailsViewModelTests {
    private let harness = Harness()

    // MARK: Every email

    @Test func `every email shows, most recent first`() async throws {
        try await harness.signIn()
        let viewModel = EmailsViewModel(repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.list?.items.map(\.id) == ["7", "6", "5", "4", "3", "2", "1"])
        #expect(viewModel.state.footer == .end)
    }

    @Test func `coming back from an email keeps the pages added`() async throws {
        try await harness.signIn()
        let viewModel = EmailsViewModel(repository: harness.logsRepository, pageSize: 3)
        await viewModel.appear()
        await viewModel.loadMore()

        await viewModel.appear()

        #expect(viewModel.state.list?.items.count == 6)
    }

    @Test func `with small pages, load more adds the rest, then ends`() async throws {
        try await harness.signIn()
        let viewModel = EmailsViewModel(repository: harness.logsRepository, pageSize: 3)
        await viewModel.load()

        #expect(viewModel.state.list?.items.count == 3)
        #expect(viewModel.state.footer == .idle)

        await viewModel.loadMore()
        await viewModel.loadMore()

        #expect(viewModel.state.list?.items.map(\.id) == ["7", "6", "5", "4", "3", "2", "1"])
        #expect(viewModel.state.paging.added == 1)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `a page that fails says why, and trying again loads it`() async throws {
        try await harness.signIn()
        let viewModel = EmailsViewModel(repository: harness.logsRepository, pageSize: 3)
        await viewModel.load()
        harness.monica.settings.accountLogs.failsNextPage = true

        await viewModel.loadMore()

        #expect(viewModel.state.footer == .failed(.unexpectedAnswer))

        await viewModel.retryMore()

        #expect(viewModel.state.list?.items.count == 6)
    }

    @Test func `offline, the recent emails kept stand in and older ones need a connection`() async throws {
        try await harness.signIn()
        let readAt = harness.clock.now
        _ = try await harness.logsRepository.recentEmails()
        harness.clock.advance(by: 60)
        harness.monica.settings.unreachable = true
        let viewModel = EmailsViewModel(repository: harness.logsRepository)

        #expect(viewModel.state.list?.items.count == 5)

        await viewModel.load()

        #expect(viewModel.state.staleSince == readAt)
        #expect(viewModel.state.footer == .offline)

        await viewModel.retryMore()

        #expect(viewModel.state.paging.moreFailed == .unreachable)

        harness.monica.settings.unreachable = false
        await viewModel.retryMore()

        #expect(viewModel.state.staleSince == nil)
        #expect(viewModel.state.list?.items.count == 7)
    }

    @Test func `nothing kept and offline shows the connection error`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = EmailsViewModel(repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.loadError == .unreachable)
    }

    // MARK: One email

    private func email(_ id: String) -> EmailSent {
        FakeMonica.AccountLogs.sampleEmails.first { $0.id == id }.map {
            EmailSent(id: $0.id, subject: $0.subject, emailAddress: $0.emailAddress, status: $0.status, sentAt: $0.sentAt)
        } ?? EmailSent(id: id, subject: nil, emailAddress: "", status: .sent, sentAt: nil)
    }

    @Test func `an email opens with what its row knew, then reads its copy as text`() async throws {
        try await harness.signIn()
        let viewModel = EmailViewModel(email: email("7"), repository: harness.logsRepository)

        #expect(viewModel.state.copy == .loading)
        #expect(viewModel.state.email.subject == "A sign-in from a new place")

        await viewModel.load()

        guard case let .ready(text) = viewModel.state.copy else {
            Issue.record("No copy: \(viewModel.state.copy)")
            return
        }
        #expect(text.hasPrefix("Hello Michael\n\nSomebody signed in"))
        #expect(text.contains("Place Scranton & around"))
        #expect(text.contains("Settings › Security"))
        #expect(!text.contains("color"))
    }

    @Test func `an email whose copy was not kept says so`() async throws {
        try await harness.signIn()
        let viewModel = EmailViewModel(email: email("2"), repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.copy == .notKept)
    }

    @Test func `an email the instance no longer has says so`() async throws {
        try await harness.signIn()
        let viewModel = EmailViewModel(email: email("99"), repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.copy == .failed(.unexpectedAnswer))
    }

    @Test func `offline, an email read before shows its copy and since when`() async throws {
        try await harness.signIn()
        let readAt = harness.clock.now
        await EmailViewModel(email: email("6"), repository: harness.logsRepository).load()
        harness.clock.advance(by: 60)
        harness.monica.settings.unreachable = true
        let viewModel = EmailViewModel(email: email("6"), repository: harness.logsRepository)

        #expect(viewModel.state.copy == .ready("Your link to sign in."))

        await viewModel.load()

        #expect(viewModel.state.copy == .ready("Your link to sign in."))
        #expect(viewModel.state.staleSince == readAt)
    }

    @Test func `offline, an email never read shows the error, and trying again online reads it`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = EmailViewModel(email: email("5"), repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.copy == .failed(.unreachable))

        harness.monica.settings.unreachable = false
        await viewModel.load()

        #expect(viewModel.state.copy == .ready("Your link to sign in."))
    }
}
