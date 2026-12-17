// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The People screen of one vault: its people in the instance's order, a hundred at a time, for one
/// filter and search. See `specs/007-contacts-list/research.md`, R1, R2, R6 and R7.
@MainActor
@Observable
final class PeopleViewModel {
    /// How long typing must stop before the search is sent.
    static let searchPause: Duration = .milliseconds(300)

    private(set) var state = PeopleUiState()
    let id: String
    private let vaults: VaultRepository
    private let contacts: ContactRepository
    private let avatars: AvatarRepository
    /// Waits before a search; a no-op in tests.
    private let pause: @Sendable (Duration) async throws -> Void
    /// The search waiting for typing to stop, cancelled by the next keystroke.
    private var search: Task<Void, Never>?
    /// Counts the lists asked: an answer for an earlier one (another filter or search) is dropped.
    private var generation = 0
    /// How many pages of the current list are loaded.
    private var pagesLoaded = 0

    init(
        id: String,
        vaults: VaultRepository,
        contacts: ContactRepository,
        avatars: AvatarRepository,
        pause: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.id = id
        self.vaults = vaults
        self.contacts = contacts
        self.avatars = avatars
        self.pause = pause
    }

    /// Shows the vault from the copy (the vaults list and the dashboard just wrote it), then the
    /// first page of people.
    func load() async {
        state.vaults = vaults.cachedVaults()?.value ?? []
        if state.vault.vault == nil, let vault = vaults.cachedVault(id: id)?.value {
            state.vault = .loaded(vault, staleSince: nil)
            if state.vaults.isEmpty {
                state.vaults = [vault]
            }
        }
        state.photoBase = contacts.instanceBase
        await loadFirstPage(keepingRows: false)
    }

    func tryAgain() async {
        await load()
    }

    /// Shows another filter, within the current search.
    func select(_ filter: ContactFilter) async {
        guard filter != state.filter else { return }
        search?.cancel()
        state.filter = filter
        await loadFirstPage(keepingRows: false)
    }

    /// Changes the search; once typing stops for a moment, the list is asked again. The people
    /// shown stay until the answer arrives.
    func setQuery(_ query: String) {
        guard query != state.query else { return }
        state.query = query
        search?.cancel()
        let pause = pause
        search = Task {
            do {
                try await pause(Self.searchPause)
            } catch {
                return
            }
            // A keystroke during the pause cancelled this search, however the pause ended.
            guard !Task.isCancelled else { return }
            await loadFirstPage(keepingRows: true)
        }
    }

    /// Waits for the search started by the last keystroke; for tests.
    func searchFinished() async {
        await search?.value
    }

    /// Asks the next page, when there is one and none is on its way.
    func loadMore() async {
        guard state.hasMore, !state.isLoadingMore, case let .loaded(rows, _, _) = state.list else { return }
        let asked = generation
        state.isLoadingMore = true
        do {
            let page = try await contacts.page(vaultID: id, filter: state.filter, query: state.query, page: pagesLoaded + 1)
            guard asked == generation else { return }
            state.isLoadingMore = false
            pagesLoaded += 1
            // People who moved across a page boundary since are not shown twice.
            let known = Set(rows.map(\.id))
            let added = page.rows.filter { !known.contains($0.id) }
            // An empty page while people seemed missing: the instance holds fewer now.
            let total = page.rows.isEmpty ? rows.count : page.total
            state.list = .loaded(rows: rows + added, total: total, staleSince: nil)
        } catch {
            guard asked == generation else { return }
            state.isLoadingMore = false
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound:
                state.vault = .notFound
            case let .failed(error):
                state.pageFailed = error
            case .invalid:
                state.pageFailed = .unexpectedAnswer
            }
        }
    }

    /// Asks the page that failed again.
    func retryPage() async {
        state.pageFailed = nil
        await loadMore()
    }

    /// Loads the photo of a person's face as their row appears, once; one already shown is asked
    /// again when its hour is over. A photo that cannot be loaded leaves the face's initials (or the
    /// photo the phone holds).
    func loadAvatar(for row: ContactRow) async {
        guard let address = state.face(of: row).avatarURL, let data = await avatars.avatar(at: address) else { return }
        state.avatars[address] = data
    }

    /// Shows at once the photos of the people listed that the phone already holds.
    private func seedPhotos() {
        let missing = state.rows.compactMap { state.face(of: $0).avatarURL }.filter { state.avatars[$0] == nil }
        state.avatars.merge(avatars.cached(at: missing)) { current, _ in current }
    }

    // MARK: Loading

    /// Shows the copy of the current filter at once (narrowed by the search), then asks the first
    /// page of the current filter and search. `keepingRows` keeps the people shown until the answer
    /// arrives (a search being refined) rather than showing the copy or the loading state. When the
    /// instance cannot be reached, the copy stays, said not up to date, and is searched on the phone.
    private func loadFirstPage(keepingRows: Bool) async {
        generation += 1
        let asked = generation
        state.pageFailed = nil
        state.isLoadingMore = false
        let cached = contacts.cachedContacts(vaultID: id, filter: state.filter)
        if !keepingRows || state.rows.isEmpty {
            // A "not up to date" line already shown stays until the instance answers.
            state.list = cached.map { copy(of: $0, staleSince: state.staleSince) } ?? .loading
            seedPhotos()
        }
        do {
            let page = try await contacts.page(vaultID: id, filter: state.filter, query: state.query, page: 1)
            guard asked == generation else { return }
            pagesLoaded = 1
            state.list = .loaded(rows: page.rows, total: page.total, staleSince: nil)
            seedPhotos()
        } catch {
            guard asked == generation else { return }
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound:
                state.vault = .notFound
                contacts.forget(vaultID: id)
            case let .failed(error):
                state.list = cached.map { copy(of: $0, staleSince: $0.updatedAt) } ?? .failed(error)
            case .invalid:
                state.list = cached.map { copy(of: $0, staleSince: $0.updatedAt) } ?? .failed(.unexpectedAnswer)
            }
        }
    }

    /// The copy of a list, narrowed to the current search with the phone's own matching.
    private func copy(of cached: Cached<[ContactRow]>, staleSince: Date?) -> ListState {
        let rows = cached.value.filter { matches($0, query: state.query) }
        return .loaded(rows: rows, total: rows.count, staleSince: staleSince)
    }
}
