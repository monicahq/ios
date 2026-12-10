// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// Every email sent, most recent first, a page at a time, as the web's Emails sent page. Offline,
/// the recent emails kept for the Logs page stand in. See `specs/019-account-logs/data-model.md`.
@MainActor
@Observable
final class EmailsViewModel {
    private(set) var state = EmailsUiState()
    private let repository: AccountLogsRepository
    private let pageSize: Int
    private var hasAppeared = false

    init(repository: AccountLogsRepository, pageSize: Int = AccountLogsRepository.emailsPageSize) {
        self.repository = repository
        self.pageSize = pageSize
        if let kept = repository.cachedRecentEmails()?.value {
            // The kept emails are only the first few: the list is complete only when they are all.
            state.list = PagedList().replacingFirst(page: kept.emails, total: kept.total, pageSize: kept.emails.count)
        }
    }

    /// The first time the list shows: coming back from an email keeps the pages added and the place.
    func appear() async {
        guard !hasAppeared else { return }
        hasAppeared = true
        await load()
    }

    /// Reads the first page; offline, the copy stays with the day it was read.
    func load() async {
        do {
            let page = try await repository.emails(page: 1, pageSize: pageSize)
            state.list = PagedList().replacingFirst(page: page.items, total: page.total, pageSize: pageSize)
            state.loadError = nil
            state.staleSince = nil
            state.paging = PagingState()
        } catch {
            guard let failure = LogsViewModel.failure(error) else { return }
            if state.list == nil {
                state.loadError = failure
            } else {
                state.staleSince = repository.cachedRecentEmails()?.updatedAt
            }
        }
    }

    /// Asks the next page, when there is one and none is on its way.
    func loadMore() async {
        guard state.footer == .idle, let next = state.list?.nextPage else { return }
        let shown = state.list?.items.count ?? 0
        state.paging = PagingState(isLoadingMore: true)
        do {
            let page = try await repository.emails(page: next, pageSize: pageSize)
            state.list = state.list?.appending(page: page.items, total: page.total, pageSize: pageSize)
            state.paging = PagingState(added: (state.list?.items.count ?? 0) - shown)
        } catch {
            state.paging = PagingState(moreFailed: LogsViewModel.failure(error))
        }
    }

    /// Try again under the list: the next page, or the first one when the list shows the copy.
    func retryMore() async {
        guard state.staleSince != nil else {
            state.paging = PagingState()
            await loadMore()
            return
        }
        state.paging = PagingState(isLoadingMore: true)
        await load()
        state.paging = state.staleSince == nil ? PagingState() : PagingState(moreFailed: .unreachable)
    }
}
