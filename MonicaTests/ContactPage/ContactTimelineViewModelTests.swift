// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A contact's whole timeline: every state of `ContactTimelineUiState` and every event of
/// `ContactTimelineViewModel`. See `specs/015-contact-timeline/data-model.md`.
@MainActor
struct ContactTimelineViewModelTests {
    private let harness = Harness()

    private func signedIn(contactID: String = "chandlerbing") async throws -> ContactTimelineViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        var sheets = FakeMonica.sheetsOfTheDesign
        sheets["gunther"] = FakeMonica.longTimeline
        sheets["nobody"] = FakeMonica.ContactSheet(
            contact: FakeMonica.contactJSON(id: "nobody", name: "Nobody Home"),
            pages: FakeMonica.pagesJSON([])
        )
        harness.monica.settings.contactSheets = sheets
        try await harness.signIn()
        return viewModel(contactID: contactID)
    }

    private func viewModel(contactID: String = "chandlerbing") -> ContactTimelineViewModel {
        ContactTimelineViewModel(vaultID: "personal", contactID: contactID, repository: harness.contactPageRepository)
    }

    private func pageRequests() -> [String] {
        harness.monica.requests
            .filter { $0.url.path().hasSuffix("/life-events") }
            .compactMap { URLComponents(url: $0.url, resolvingAgainstBaseURL: false)?.queryItems }
            .map { items in
                items.filter { ["slice", "page"].contains($0.name) }.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&")
            }
    }

    /// Gives the page asked a chance to be under way, without a real delay.
    private func untilLoadingMore(_ viewModel: ContactTimelineViewModel) async {
        for _ in 0 ..< 1000 where viewModel.state.more != .loading {
            await Task.yield()
        }
    }

    /// Loaded online once, then offline with a new view model, as after a relaunch: the date the copy
    /// was made.
    private func offlineAfterLoading(contactID: String = "chandlerbing") async throws -> (ContactTimelineViewModel, Date) {
        let online = try await signedIn(contactID: contactID)
        await online.load()
        let loadedAt = harness.clock.now
        harness.clock.advance(by: 600)
        harness.monica.settings.unreachable = true
        return (viewModel(contactID: contactID), loadedAt)
    }

    // MARK: Opening (User Story 1)

    @Test func `starts loading, with nothing to show yet`() async throws {
        let state = try await signedIn().state

        #expect(state.timeline == .loading)
        #expect(state.more == .idle)
        #expect(state.footer == .none)
        #expect(state.name == nil)
    }

    @Test func `shows upcoming first, then the past by year, with their full counts`() async throws {
        let viewModel = try await signedIn()

        await viewModel.load()

        let timeline = try #require(viewModel.state.timeline.value)
        #expect(viewModel.state.timeline.staleSince == nil)
        #expect(timeline.sections.map(\.kind) == [.upcoming, .year(2009), .year(2008), .year(2006)])
        #expect(timeline.sections.map(\.count) == [2, 2, 2, 2])
        #expect(viewModel.state.footer == .none)
    }

    @Test func `the title names the contact whose page was kept`() async throws {
        let viewModel = try await signedIn()
        _ = try await harness.contactPageRepository.part(.contact, vaultID: "personal", contactID: "chandlerbing")

        await viewModel.load()

        #expect(viewModel.state.name == "Chandler Bing")
    }

    @Test func `a contact without life events shows the empty timeline`() async throws {
        let viewModel = try await signedIn(contactID: "nobody")

        await viewModel.load()

        #expect(viewModel.state.timeline.value?.isEmpty == true)
        #expect(viewModel.state.footer == .none)
    }

    @Test func `with no copy, offline says why`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.unreachable = true

        await viewModel.load()

        #expect(viewModel.state.timeline == .failed(.unreachable))
    }

    @Test func `a contact that is gone is not found`() async throws {
        let viewModel = try await signedIn(contactID: "ghost")

        await viewModel.load()

        #expect(viewModel.state.timeline == .notFound)
    }

    @Test func `after the session ends, nothing changes`() async throws {
        let viewModel = try await signedIn()
        await harness.sessionManager.logOut()

        await viewModel.load()

        #expect(viewModel.state.timeline == .loading)
    }

    // MARK: Paging (User Story 2)

    @Test func `a long timeline loads page after page to its end`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        #expect(viewModel.state.timeline.value?.past.count == 30)
        #expect(viewModel.state.footer == .loading)

        await viewModel.loadMore()
        #expect(viewModel.state.timeline.value?.past.count == 60)
        #expect(viewModel.state.more == .idle)
        #expect(viewModel.state.arrived == 30)
        #expect(viewModel.state.arrivedFirstID == "g31")

        viewModel.announced()
        #expect(viewModel.state.arrived == nil)
        #expect(viewModel.state.arrivedFirstID == nil)

        await viewModel.loadMore()
        #expect(viewModel.state.timeline.value?.past.count == 75)
        #expect(viewModel.state.arrived == 15)
        #expect(viewModel.state.footer == .none)

        await viewModel.loadMore()
        #expect(pageRequests() == ["slice=upcoming&page=1", "slice=past&page=1", "slice=past&page=2", "slice=past&page=3"]
            || pageRequests() == ["slice=past&page=1", "slice=upcoming&page=1", "slice=past&page=2", "slice=past&page=3"])
        #expect(viewModel.state.timeline.value?.sections.map(\.count) == [20, 20, 20, 15])
    }

    @Test func `a page asked while another loads is not asked twice`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        harness.monica.settings.override = { request in
            request.url.query()?.contains("page=2") == true ? .delayed(0.2, .failure(.notConnectedToInternet)) : nil
        }

        async let first: Void = viewModel.loadMore()
        await untilLoadingMore(viewModel)
        #expect(viewModel.state.more == .loading)
        await viewModel.loadMore()
        await first

        #expect(pageRequests().count(where: { $0 == "slice=past&page=2" }) == 1)
    }

    @Test func `a page that fails keeps the rows and offers to try again`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        harness.monica.settings.unreachable = true

        await viewModel.loadMore()

        #expect(viewModel.state.timeline.value?.past.count == 30)
        #expect(viewModel.state.more == .failed(.unreachable))
        #expect(viewModel.state.footer == .failed(.unreachable))

        // Reaching the end again does not ask: only "Try again" does.
        await viewModel.loadMore()
        #expect(pageRequests().count(where: { $0 == "slice=past&page=2" }) == 1)

        harness.monica.settings.unreachable = false
        await viewModel.tryAgainMore()
        #expect(viewModel.state.timeline.value?.past.count == 60)
        #expect(viewModel.state.more == .idle)
    }

    @Test func `trying again does nothing unless a page failed`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()

        await viewModel.tryAgainMore()

        #expect(viewModel.state.timeline.value?.past.count == 30)
    }

    @Test func `nothing is asked before the first load or once everything is loaded`() async throws {
        let viewModel = try await signedIn()

        await viewModel.loadMore()
        #expect(pageRequests().isEmpty)

        await viewModel.load()
        await viewModel.loadMore()
        #expect(pageRequests().count == 2)
    }

    @Test func `a contact deleted while paging is not found, and forgotten`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        harness.monica.settings.contactSheets["gunther"] = nil

        await viewModel.loadMore()

        #expect(viewModel.state.timeline == .notFound)
        #expect(harness.contactPageRepository.cachedWholeTimeline(vaultID: "personal", contactID: "gunther") == nil)
    }

    @Test func `a page that answers after a refresh is not merged`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        harness.monica.settings.override = { request in
            guard request.url.query()?.contains("page=2") == true else { return nil }
            let rows = (31 ... 60).map { index in
                FakeMonica.lifeEvent("late\(index)", "Late", "2025-01-01", contact: ("gunther", "Gunther Central"))
            }
            return .delayed(0.2, FakeMonica.page(rows, perPage: 30, page: 2))
        }

        async let more: Void = viewModel.loadMore()
        await untilLoadingMore(viewModel)
        await viewModel.refresh()
        await more

        #expect(viewModel.state.timeline.value?.past.count == 30)
        #expect(viewModel.state.timeline.value?.past.contains { $0.id.hasPrefix("late") } == false)
        #expect(viewModel.state.more == .idle)
    }

    // MARK: Offline (User Story 3)

    @Test func `the copy of the last first load shows at once, said not up to date offline`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()

        await viewModel.load()

        #expect(viewModel.state.timeline.value?.upcoming.count == 2)
        #expect(viewModel.state.timeline.staleSince == loadedAt)
    }

    @Test func `back online, the instance's answer replaces the copy`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        await viewModel.load()
        harness.monica.settings.unreachable = false

        await viewModel.refresh()

        #expect(viewModel.state.timeline.staleSince == nil)
        #expect(viewModel.state.timeline.value?.past.count == 6)
    }

    @Test func `offline, the next page says it could not be loaded`() async throws {
        let (viewModel, _) = try await offlineAfterLoading(contactID: "gunther")
        await viewModel.load()

        await viewModel.loadMore()

        #expect(viewModel.state.timeline.value?.past.count == 30)
        #expect(viewModel.state.footer == .failed(.unreachable))
    }

    @Test func `a contact deleted meanwhile is not found, and its copy is forgotten`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        harness.monica.settings.unreachable = false
        harness.monica.settings.contactSheets["chandlerbing"] = nil

        await viewModel.load()

        #expect(viewModel.state.timeline == .notFound)
        #expect(harness.contactPageRepository.cachedWholeTimeline(vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test func `refreshing starts again from the first page`() async throws {
        let viewModel = try await signedIn(contactID: "gunther")
        await viewModel.load()
        await viewModel.loadMore()

        await viewModel.refresh()

        #expect(viewModel.state.timeline.value?.past.count == 30)
        #expect(viewModel.state.footer == .loading)
    }
}
