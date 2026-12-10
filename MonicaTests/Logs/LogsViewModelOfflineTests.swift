// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Logs page without a connection: the copy stays readable and says since when.
@MainActor
struct LogsViewModelOfflineTests {
    private let harness = Harness()

    /// Read online once, an hour ago, then reopened with the instance out of reach.
    private func offline() async throws -> (LogsViewModel, readAt: Date) {
        try await harness.signIn()
        let readAt = harness.clock.now
        await LogsViewModel(repository: harness.logsRepository).load()
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        return (LogsViewModel(repository: harness.logsRepository), readAt)
    }

    @Test func `the copy shows at once, before any answer`() async throws {
        let (viewModel, _) = try await offline()

        #expect(viewModel.state.activity?.items.count == 50)
        #expect(viewModel.state.emails?.emails.count == 5)
        #expect(!viewModel.state.isLoading)
    }

    @Test func `offline, the copy says it is not up to date and since when`() async throws {
        let (viewModel, readAt) = try await offline()

        await viewModel.load()

        #expect(viewModel.state.staleSince == readAt)
        #expect(viewModel.state.activity?.items.count == 50)
        #expect(viewModel.state.loadError == nil)
    }

    @Test func `offline, older entries say a connection is needed`() async throws {
        let (viewModel, _) = try await offline()
        await viewModel.load()
        let asked = harness.monica.requests.count

        await viewModel.loadMore()

        #expect(viewModel.state.footer == .offline)
        #expect(harness.monica.requests.count == asked)
    }

    @Test func `still offline, trying again says so again`() async throws {
        let (viewModel, readAt) = try await offline()
        await viewModel.load()

        await viewModel.retryMore()

        #expect(viewModel.state.staleSince == readAt)
        #expect(viewModel.state.paging.moreFailed == .unreachable)
        #expect(viewModel.state.footer == .offline)
    }

    @Test func `back online, trying again updates the page and loads the older entries`() async throws {
        let (viewModel, _) = try await offline()
        await viewModel.load()
        harness.monica.settings.unreachable = false

        await viewModel.retryMore()

        #expect(viewModel.state.staleSince == nil)
        #expect(viewModel.state.activity?.items.count == 60)
        #expect(viewModel.state.footer == .end)
    }

    @Test func `a page lost on the way says a connection is needed`() async throws {
        try await harness.signIn()
        let viewModel = LogsViewModel(repository: harness.logsRepository)
        await viewModel.load()
        harness.monica.settings.unreachable = true

        await viewModel.loadMore()

        #expect(viewModel.state.footer == .offline)
        #expect(viewModel.state.paging.moreFailed == .unreachable)
    }

    @Test func `nothing kept and offline shows the connection error`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = LogsViewModel(repository: harness.logsRepository)

        await viewModel.load()

        #expect(viewModel.state.loadError == .unreachable)
    }

    @Test func `the copy is erased with the session`() async throws {
        _ = try await offline()

        await harness.sessionManager.logOut()

        let viewModel = LogsViewModel(repository: harness.logsRepository)
        #expect(viewModel.state.activity == nil)
        #expect(viewModel.state.emails == nil)
    }
}
