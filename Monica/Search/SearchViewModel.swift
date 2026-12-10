// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The Search screen of one vault: the people the vault search finds for the text typed, 25 at a
/// time, or offline the people kept on the phone who match. See
/// `specs/008-contact-search/data-model.md`, "Transitions", and `research.md`, R3 and R4.
@MainActor
@Observable
final class SearchViewModel {
    private(set) var state: SearchUiState
    private let search: SearchRepository
    private let contacts: ContactRepository
    private let vaults: VaultRepository
    private let now: () -> Date
    /// Waits before a search; a no-op in tests.
    private let pause: @Sendable (Duration) async throws -> Void
    /// The search waiting for typing to stop, or on its way.
    private var task: Task<Void, Never>?
    /// Counts the searches asked: an answer for an earlier text or scope is dropped.
    private var generation = 0

    init(
        vaultID: String,
        search: SearchRepository,
        contacts: ContactRepository,
        vaults: VaultRepository,
        now: @escaping () -> Date = Date.init,
        pause: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        state = SearchUiState(vaultID: vaultID)
        self.search = search
        self.contacts = contacts
        self.vaults = vaults
        self.now = now
        self.pause = pause
    }

    /// Changes the text; once typing stops for a moment, it is searched.
    func setQuery(_ text: String) {
        let text = String(text.prefix(SearchRepository.longestQuery))
        guard text != state.query else { return }
        state.query = text
        restart(waiting: true)
    }

    /// The keyboard's Search key: searches at once.
    func searchNow() {
        restart(waiting: false)
    }

    /// Searches the current text in another scope, at once.
    func select(_ scope: SearchScope) {
        guard scope != state.scope else { return }
        state.scope = scope
        restart(waiting: false)
    }

    func tryAgain() {
        restart(waiting: false)
    }

    /// Waits for the search started last; for tests.
    func searchFinished() async {
        await task?.value
    }

    /// Asks the next page, when there is one and none is on its way.
    func loadMore() async {
        guard state.hasMore, case let .found(people, _, .some(next)) = state.phase else { return }
        let asked = generation
        state.isLoadingMore = true
        do {
            let page = try await search.people(vaultID: state.vaultID, query: state.query, scope: state.scope, page: next)
            guard asked == generation else { return }
            state.isLoadingMore = false
            // People who moved across a page boundary since are not shown twice.
            let known = Set(people.map(\.id))
            let added = page.people.filter { !known.contains($0.id) }
            state.phase = .found(people: people + added, total: page.total, nextPage: page.nextPage)
        } catch {
            guard asked == generation else { return }
            state.isLoadingMore = false
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case let .failed(error):
                state.pageFailed = error
            case .notFound, .invalid:
                state.pageFailed = .unexpectedAnswer
            }
        }
    }

    /// Asks the page that failed again.
    func retryPage() async {
        state.pageFailed = nil
        await loadMore()
    }

    // MARK: Searching

    /// Drops the search under way and starts the one the state now asks for: nothing for an empty
    /// or too short text, else a search after the pause or at once.
    private func restart(waiting: Bool) {
        task?.cancel()
        generation += 1
        state.isSearching = false
        state.isLoadingMore = false
        state.pageFailed = nil
        guard !state.trimmedQuery.isEmpty else {
            state.phase = .idle
            return
        }
        guard isLongEnough(state.query) else {
            state.phase = .tooShort
            return
        }
        let asked = generation
        let pause = pause
        task = Task {
            if waiting {
                do {
                    try await pause(PeopleViewModel.searchPause)
                } catch {
                    return
                }
            }
            // A keystroke during the pause cancelled this search, however the pause ended.
            guard !Task.isCancelled else { return }
            await ask(asked)
        }
    }

    /// Asks the first page. The people shown stay while it is on its way.
    private func ask(_ asked: Int) async {
        if state.people.isEmpty {
            state.phase = .searching
        } else {
            state.isSearching = true
        }
        let query = state.query
        let scope = state.scope
        do {
            let page = try await search.people(vaultID: state.vaultID, query: query, scope: scope, page: 1)
            guard asked == generation else { return }
            state.isSearching = false
            state.answered = Answered(query: query, scope: scope, date: now())
            state.phase = page.people.isEmpty ? .nothing : .found(people: page.people, total: page.total, nextPage: page.nextPage)
        } catch {
            guard asked == generation else { return }
            state.isSearching = false
            state.answered = Answered(query: query, scope: scope, date: now())
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .failed(.unavailable):
                state.phase = .unavailable
            case let .failed(error) where error.isNetwork:
                state.phase = searchKept(query: query, scope: scope)
            case let .failed(error):
                state.phase = .failed(error)
            case .invalid:
                // The instance found the text too short, which the phone did not expect.
                state.phase = .tooShort
            case .notFound:
                state.phase = .failed(.unexpectedAnswer)
            }
        }
    }

    /// Offline: the people kept on the phone for the scope who match, or `needsConnection` when
    /// none was ever kept.
    private func searchKept(query: String, scope: SearchScope) -> SearchPhase {
        guard let kept = contacts.keptPeople(vaultID: scope == .vault ? state.vaultID : nil) else { return .needsConnection }
        let names = Dictionary((vaults.cachedVaults()?.value ?? []).map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return .offline(people: offlineMatches(kept.value, words: searchWords(query), vaultNames: names), since: kept.updatedAt)
    }
}
