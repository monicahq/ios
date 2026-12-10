// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The Logs page: the account's Activity, newest first and a page at a time, and the most recent
/// emails sent. It shows the copy at once, offline too, then the instance's answer. Nothing here is
/// ever written. See `specs/019-account-logs/data-model.md`, Transitions.
@MainActor
@Observable
final class LogsViewModel {
    private(set) var state = LogsUiState()
    private let repository: AccountLogsRepository
    private var hasAppeared = false

    init(repository: AccountLogsRepository) {
        self.repository = repository
        if let kept = repository.cachedActivity()?.value {
            state.activity = PagedList().replacingFirst(
                page: kept.entries, total: kept.total, pageSize: AccountLogsRepository.activityPageSize
            )
        }
        state.emails = repository.cachedRecentEmails()?.value
    }

    // MARK: Loading

    /// The first time the page shows: coming back from an email keeps the pages added and the place.
    func appear() async {
        guard !hasAppeared else { return }
        hasAppeared = true
        await load()
    }

    /// Reads the first page of Activity and the recent emails, side by side. What is shown stays
    /// when the instance cannot answer, with the day it was read.
    func load() async {
        let repository = repository
        async let activity = Self.result { () async throws(ApiError) in try await repository.activity(page: 1) }
        async let emails = Self.result { () async throws(ApiError) in try await repository.recentEmails() }
        let (foundActivity, foundEmails) = await (activity, emails)
        var reached = false
        switch foundActivity {
        case let .success(page):
            reached = true
            state.activity = PagedList().replacingFirst(
                page: page.items, total: page.total, pageSize: AccountLogsRepository.activityPageSize
            )
            state.activityError = nil
            state.paging = PagingState()
        case let .failure(error):
            if let failure = Self.failure(error), state.activity == nil {
                state.activityError = failure
            }
        }
        switch foundEmails {
        case let .success(kept):
            reached = true
            state.emails = kept
            state.emailsError = nil
        case let .failure(error):
            if let failure = Self.failure(error), state.emails == nil {
                state.emailsError = failure
            }
        }
        state.staleSince = reached ? nil : staleSince(after: foundActivity, foundEmails)
    }

    /// Pull to refresh: Activity from its first page again, and the recent emails.
    func refresh() async {
        state.isRefreshing = true
        await load()
        state.isRefreshing = false
    }

    /// Asks the next page of Activity, when there is one and none is on its way. Offline, the copy's
    /// end says a connection is needed until Try again.
    func loadMore() async {
        guard state.footer == .idle, let list = state.activity, let next = list.nextPage else { return }
        let shown = state.activity?.items.count ?? 0
        state.paging = PagingState(isLoadingMore: true)
        do {
            let page = try await repository.activity(page: next)
            state.activity = state.activity?.appending(
                page: page.items, total: page.total, pageSize: AccountLogsRepository.activityPageSize
            )
            state.paging = PagingState(added: (state.activity?.items.count ?? 0) - shown)
        } catch {
            state.paging = PagingState(moreFailed: Self.failure(error))
        }
    }

    /// Try again under the list, or under the offline notice: the next page, or everything when the
    /// page shows the copy. Still offline, it says so again.
    func retryMore() async {
        if state.staleSince != nil {
            state.paging = PagingState(isLoadingMore: true)
            await load()
            guard state.staleSince == nil else {
                state.paging = PagingState(moreFailed: .unreachable)
                return
            }
        }
        state.paging = PagingState()
        await loadMore()
    }

    // MARK: Private

    /// When nothing reached the instance and a copy is shown, the day it was read.
    private func staleSince(
        after activity: Result<ListPage<LogEntry>, ApiError>, _ emails: Result<KeptEmails, ApiError>
    ) -> Date? {
        let ended = [activity.failure, emails.failure].contains { $0 != nil && Self.failure($0) == nil }
        guard !ended, state.activity != nil || state.emails != nil else { return nil }
        return [repository.cachedActivity()?.updatedAt, repository.cachedRecentEmails()?.updatedAt].compactMap(\.self).min()
    }

    /// What a failure shows; nil when it shows nothing because the session ended or the task was
    /// cancelled, as on every screen.
    static func failure(_ error: ApiError?) -> AuthError? {
        switch error {
        case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled), nil:
            nil
        case let .failed(error):
            error
        case .notFound, .invalid:
            .unexpectedAnswer
        }
    }

    static func result<Value>(_ work: () async throws(ApiError) -> Value) async -> Result<Value, ApiError> {
        do {
            return try await .success(work())
        } catch {
            return .failure(error)
        }
    }
}

extension Result {
    var failure: Failure? {
        if case let .failure(error) = self {
            return error
        }
        return nil
    }
}
