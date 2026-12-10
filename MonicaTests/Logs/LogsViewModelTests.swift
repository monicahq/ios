// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Logs page online: Activity a page at a time, and the most recent emails sent.
@MainActor
struct LogsViewModelTests {
    private let harness = Harness()

    private func loaded() async throws -> LogsViewModel {
        try await harness.signIn()
        let viewModel = LogsViewModel(repository: harness.logsRepository)
        await viewModel.load()
        return viewModel
    }

    private func entry(_ id: String) -> LogEntry {
        LogEntry(id: id, author: "Pam", action: "x", description: "Did x", ipAddress: nil, createdAt: .distantFuture)
    }

    // MARK: Activity

    @Test func `nothing kept, the page loads, then shows the first entries`() async throws {
        try await harness.signIn()
        let viewModel = LogsViewModel(repository: harness.logsRepository)

        #expect(viewModel.state.isLoading)

        await viewModel.load()

        #expect(!viewModel.state.isLoading)
        #expect(viewModel.state.activity?.items.count == 50)
        #expect(viewModel.state.activity?.items.first?.author == "Michael Scott")
        #expect(viewModel.state.footer == .idle)
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `load more adds the older entries until none remain, never twice`() async throws {
        let viewModel = try await loaded()

        await viewModel.loadMore()

        #expect(viewModel.state.activity?.items.count == 60)
        #expect(Set(viewModel.state.activity?.items.map(\.id) ?? []).count == 60)
        #expect(viewModel.state.activity?.items.last?.id == "1")
        #expect(viewModel.state.paging.added == 10)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `an entry written between two pages shows no entry twice`() async throws {
        let viewModel = try await loaded()
        harness.monica.settings.accountLogs.entries.insert(entry("61"), at: 0)

        await viewModel.loadMore()

        let ids = viewModel.state.activity?.items.map(\.id) ?? []
        #expect(ids.count == 60)
        #expect(Set(ids).count == ids.count)
        #expect(viewModel.state.paging.added == 10)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `a page that fails says why, and trying again loads it`() async throws {
        let viewModel = try await loaded()
        harness.monica.settings.accountLogs.failsNextPage = true

        await viewModel.loadMore()

        #expect(viewModel.state.footer == .failed(.unexpectedAnswer))
        #expect(viewModel.state.activity?.items.count == 50)

        await viewModel.retryMore()

        #expect(viewModel.state.activity?.items.count == 60)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `load more does nothing once the list is complete`() async throws {
        let viewModel = try await loaded()
        await viewModel.loadMore()
        let asked = harness.monica.requests.count

        await viewModel.loadMore()

        #expect(harness.monica.requests.count == asked)
    }

    @Test func `while a page loads, load more is not asked twice`() async throws {
        let viewModel = try await loaded()
        let asked = harness.monica.requests.count

        async let first: Void = viewModel.loadMore()
        async let second: Void = viewModel.loadMore()
        _ = await (first, second)

        #expect(harness.monica.requests.count == asked + 1)
        #expect(viewModel.state.activity?.items.count == 60)
    }

    @Test func `coming back from an email keeps the pages added`() async throws {
        try await harness.signIn()
        let viewModel = LogsViewModel(repository: harness.logsRepository)
        await viewModel.appear()
        await viewModel.loadMore()
        let asked = harness.monica.requests.count

        await viewModel.appear()

        #expect(viewModel.state.activity?.items.count == 60)
        #expect(harness.monica.requests.count == asked)
    }

    @Test func `refresh starts again from the newest entry`() async throws {
        let viewModel = try await loaded()
        await viewModel.loadMore()
        harness.monica.settings.accountLogs.entries.insert(entry("61"), at: 0)

        await viewModel.refresh()

        #expect(viewModel.state.activity?.items.count == 50)
        #expect(viewModel.state.activity?.items.first?.id == "61")
        #expect(viewModel.state.footer == .idle)
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `an account with nothing logged shows the empty state`() async throws {
        harness.monica.settings.accountLogs.entries = []
        let viewModel = try await loaded()

        #expect(viewModel.state.showsActivityEmpty)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `nothing kept and the instance unreachable shows the error`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = LogsViewModel(repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.loadError == .unreachable)
        #expect(!viewModel.state.isLoading)
        #expect(viewModel.state.staleSince == nil)
    }

    // MARK: Emails sent

    @Test func `the five most recent emails show, with Browse all when there are more`() async throws {
        let viewModel = try await loaded()

        #expect(viewModel.state.emails?.emails.map(\.id) == ["7", "6", "5", "4", "3"])
        #expect(viewModel.state.showsBrowseAllEmails)
        #expect(!viewModel.state.showsEmailsEmpty)
    }

    @Test func `with five emails or fewer there is no Browse all`() async throws {
        harness.monica.settings.accountLogs.emails = Array(FakeMonica.AccountLogs.sampleEmails.prefix(5))
        let viewModel = try await loaded()

        #expect(!viewModel.state.showsBrowseAllEmails)
    }

    @Test func `no email sent shows the empty state`() async throws {
        harness.monica.settings.accountLogs.emails = []
        let viewModel = try await loaded()

        #expect(viewModel.state.showsEmailsEmpty)
        #expect(!viewModel.state.showsBrowseAllEmails)
    }

    @Test func `the emails failing does not hide Activity`() async throws {
        try await harness.signIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/emails-sent") ? .json(500, "{}") : nil
        }
        let viewModel = LogsViewModel(repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.activity?.items.count == 50)
        #expect(viewModel.state.emailsError == .unexpectedAnswer)
        #expect(viewModel.state.loadError == nil)
    }
}
