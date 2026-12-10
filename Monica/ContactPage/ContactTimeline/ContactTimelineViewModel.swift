// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// A contact's whole timeline: the copy kept from the last first load at once, then the instance's
/// answer; the next page each time the end of the list shows. Offline, the copy stays, said not up
/// to date. See `specs/015-contact-timeline/data-model.md`, "State transitions".
@MainActor
@Observable
final class ContactTimelineViewModel {
    private(set) var state = ContactTimelineUiState()
    let vaultID: String
    let contactID: String
    private let repository: ContactPageRepository
    /// Counts the first loads, so a page asked before a refresh is not merged into its answer.
    private var generation = 0

    init(vaultID: String, contactID: String, repository: ContactPageRepository) {
        self.vaultID = vaultID
        self.contactID = contactID
        self.repository = repository
    }

    /// Shows the copy at once, then the instance's first page of each slice.
    func load() async {
        generation += 1
        let current = generation
        state.more = .idle
        if case let .contact(summary)? = repository.cachedPart(.contact, vaultID: vaultID, contactID: contactID)?.value {
            state.name = summary.name
        }
        let cached = repository.cachedWholeTimeline(vaultID: vaultID, contactID: contactID)
        // A "not up to date" line already shown stays until the instance answers.
        if let cached {
            state.timeline = .loaded(cached.value, staleSince: state.timeline.staleSince)
        } else if state.timeline.value == nil {
            state.timeline = .loading
        }
        do {
            let timeline = try await repository.wholeTimeline(vaultID: vaultID, contactID: contactID)
            guard current == generation else { return }
            state.timeline = .loaded(timeline, staleSince: nil)
        } catch {
            guard current == generation else { return }
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound:
                gone()
            case let .failed(error):
                state.timeline = cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(error)
            case .invalid:
                state.timeline = cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(.unexpectedAnswer)
            }
        }
    }

    /// Pull to refresh: from the first page again.
    func refresh() async {
        await load()
    }

    /// The next page, once: nothing while one is loading, after a failure (see `tryAgainMore`), or
    /// when everything is loaded.
    func loadMore() async {
        guard state.more == .idle else { return }
        await askNextPage()
    }

    /// The next page again, after it failed.
    func tryAgainMore() async {
        guard case .failed = state.more else { return }
        await askNextPage()
    }

    /// VoiceOver was told about the rows that arrived.
    func announced() {
        state.arrived = nil
        state.arrivedFirstID = nil
    }

    private func askNextPage() async {
        guard let next = state.timeline.value?.next else { return }
        let current = generation
        state.more = .loading
        do {
            let rows = try await repository.timelinePage(next, vaultID: vaultID, contactID: contactID)
            guard current == generation, case let .loaded(shown, staleSince) = state.timeline else { return }
            let merged = shown.merging(rows.events, of: next.slice, total: rows.total)
            let shownIDs = Set((shown.upcoming + shown.past).map(\.id))
            let new = (merged.upcoming + merged.past).filter { !shownIDs.contains($0.id) }
            state.timeline = .loaded(merged, staleSince: staleSince)
            state.more = .idle
            state.arrived = new.isEmpty ? nil : new.count
            state.arrivedFirstID = new.first?.id
        } catch {
            guard current == generation else { return }
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                // Left the screen, or the footer scrolled away: asked again when it shows.
                state.more = .idle
            case .notFound:
                gone()
            case let .failed(error):
                state.more = .failed(error)
            case .invalid:
                state.more = .failed(.unexpectedAnswer)
            }
        }
    }

    /// The contact no longer exists: said so, and nothing of theirs stays on the phone.
    private func gone() {
        state.timeline = .notFound
        state.more = .idle
        repository.forget(vaultID: vaultID, contactID: contactID)
    }
}
