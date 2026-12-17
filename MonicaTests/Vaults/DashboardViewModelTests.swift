// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct DashboardViewModelTests {
    private let harness = Harness()

    /// Signed in to the three vaults of the fake, `personal` holding the design's dashboard.
    private func signedIn(id: String = "personal") async throws -> DashboardViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.dashboards = ["personal": FakeMonica.personalDashboard]
        try await harness.signIn()
        return viewModel(id: id)
    }

    private func viewModel(id: String) -> DashboardViewModel {
        DashboardViewModel(
            id: id, vaults: harness.vaultRepository, dashboard: harness.dashboardRepository, avatars: harness.avatarRepository
        )
    }

    // MARK: The vault

    @Test func `starts loading the vault and every section`() async throws {
        let state = try await signedIn().state

        #expect(state.vault == .loading)
        #expect(DashboardSectionKind.allCases.allSatisfy { state.sections[$0] == .loading })
        #expect(state.folded.isEmpty)
    }

    @Test func `shows the vault`() async throws {
        let viewModel = try await signedIn(id: "work")

        await viewModel.load()

        #expect(viewModel.state.vaultName == "Work")
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `a vault deleted meanwhile is not found`() async throws {
        let viewModel = try await signedIn(id: "work")
        harness.monica.settings.goneVaultIDs = ["work"]

        await viewModel.load()

        #expect(viewModel.state.vault == .notFound)
    }

    @Test func `a failure says why, and trying again loads the vault`() async throws {
        let viewModel = try await signedIn(id: "family")
        harness.monica.settings.unreachable = true
        await viewModel.load()
        #expect(viewModel.state.vault == .failed(.unreachable))
        harness.monica.settings.unreachable = false

        await viewModel.tryAgain()

        #expect(viewModel.state.vaultName == "Family")
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await signedIn(id: "family")
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        await viewModel.load()

        #expect(viewModel.state.vault == .loading)
        #expect(viewModel.state.sections[.timeline] == .loading)
    }

    @Test func `a refusal of the vault is an unexpected answer`() async throws {
        let viewModel = try await signedIn(id: "family")
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/vaults/family") ? .json(422, #"{"message":"No."}"#) : nil
        }

        await viewModel.load()

        #expect(viewModel.state.vault == .failed(.unexpectedAnswer))
    }

    // MARK: The sections

    @Test func `shows the four sections, with their counts and rows`() async throws {
        let viewModel = try await signedIn()

        await viewModel.load()

        let state = viewModel.state
        #expect(state.shownSections == [.timeline, .attention, .favourites, .recent])
        #expect(state.section(.timeline)?.count == 4)
        #expect(state.section(.timeline)?.entries.count == 3)
        #expect(state.section(.attention)?.count == 3)
        #expect(state.section(.favourites)?.count == 3)
        #expect(state.section(.recent)?.count == 3)
        #expect(state.staleSince == nil)
    }

    @Test func `an empty vault shows four empty sections`() async throws {
        let viewModel = try await signedIn(id: "work")

        await viewModel.load()

        for kind in DashboardSectionKind.allCases {
            #expect(viewModel.state.section(kind)?.count == .zero)
            #expect(viewModel.state.section(kind)?.entries.isEmpty == true)
        }
    }

    @Test func `one section failing leaves the others shown, and trying again loads only it`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.failingDashboardRoutes = [.reminderDates]
        await viewModel.load()
        #expect(viewModel.state.sections[.attention] == .failed(.unreachable))
        #expect(viewModel.state.section(.timeline) != nil)
        #expect(viewModel.state.section(.favourites) != nil)
        harness.monica.settings.failingDashboardRoutes = []
        let before = harness.monica.requests.count

        await viewModel.retry(.attention)

        #expect(viewModel.state.section(.attention)?.count == 3)
        #expect(harness.monica.requests.count == before + 1)
    }

    @Test func `an instance that cannot sort by last viewed leaves Recently viewed out`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.refusesLastViewed = true

        await viewModel.load()

        #expect(viewModel.state.sections[.recent] == .unavailable)
        #expect(viewModel.state.shownSections == [.timeline, .attention, .favourites])
    }

    @Test func `a section refused for another reason fails`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/life-events") ? .json(422, #"{"message":"No."}"#) : nil
        }

        await viewModel.load()

        #expect(viewModel.state.sections[.timeline] == .failed(.unexpectedAnswer))
    }

    @Test func `photos are asked for the faces that have one`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()

        await viewModel.loadAvatars()

        let address = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/phoebe/avatar")
        #expect(viewModel.state.faceAddresses == [address])
        #expect(viewModel.state.avatars[address] == Data("phoebe".utf8))
    }

    // MARK: Folding

    @Test func `every section starts unfolded, and folds and unfolds on its own`() async throws {
        let viewModel = try await signedIn()

        viewModel.toggle(.favourites)
        #expect(viewModel.state.isFolded(.favourites))
        #expect(!viewModel.state.isFolded(.timeline))
        viewModel.toggle(.favourites)

        #expect(!viewModel.state.isFolded(.favourites))
    }

    @Test func `folds stay through a reload, and a new screen starts unfolded`() async throws {
        let viewModel = try await signedIn()
        viewModel.toggle(.timeline)

        await viewModel.load()

        #expect(viewModel.state.isFolded(.timeline))
        #expect(self.viewModel(id: "personal").state.folded.isEmpty)
    }

    // MARK: The vault menu

    @Test func `the menu lists the vaults of the list, in its order`() async throws {
        let viewModel = try await signedIn(id: "family")
        _ = try await harness.vaultRepository.vaults()

        await viewModel.load()

        #expect(viewModel.state.vaults.map(\.id) == ["personal", "family", "work"])
    }

    @Test func `with no list kept, the menu holds the vault shown`() async throws {
        let viewModel = try await signedIn(id: "family")

        await viewModel.load()

        #expect(viewModel.state.vaults.map(\.id) == ["family"])
    }

    // MARK: The offline copy

    /// The dashboard loaded, then the instance out of reach an hour later.
    private func offlineAfterLoading() async throws -> (viewModel: DashboardViewModel, loadedAt: Date) {
        let first = try await signedIn()
        _ = try await harness.vaultRepository.vaults()
        await first.load()
        await first.loadAvatars()
        let loadedAt = harness.clock.now
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        return (viewModel(id: "personal"), loadedAt)
    }

    @Test func `offline, every section opens from the copy, said not up to date`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()

        await viewModel.load()

        #expect(viewModel.state.vaultName == "Personal")
        #expect(viewModel.state.section(.timeline)?.count == 4)
        #expect(viewModel.state.section(.recent)?.count == 3)
        #expect(DashboardSectionKind.allCases.allSatisfy { viewModel.state.sections[$0]?.staleSince == loadedAt })
        #expect(viewModel.state.staleSince == loadedAt)
    }

    @Test func `offline, a photo seen online shows from the copy`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()

        await viewModel.load()

        let address = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/phoebe/avatar")
        #expect(viewModel.state.faceAddresses == [address])
        #expect(viewModel.state.avatars[address] == Data("phoebe".utf8))
    }

    @Test func `the copy shows at once, before the instance answers`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()
        harness.monica.settings.unreachable = false
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/life-events") ? .delayed(0.3, .failure(.cannotConnectToHost)) : nil
        }

        let load = Task { await viewModel.load() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(viewModel.state.section(.timeline)?.count == 4)
        await load.value

        #expect(viewModel.state.sections[.timeline]?.staleSince == loadedAt)
        #expect(viewModel.state.sections[.favourites]?.staleSince == nil)
        #expect(viewModel.state.staleSince == loadedAt)
    }

    @Test func `online, the copy is replaced by the instance's answer`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        await viewModel.load()
        harness.monica.settings.unreachable = false
        harness.monica.settings.dashboards["personal"]?.lifeEvents.removeLast()

        await viewModel.load()

        #expect(viewModel.state.section(.timeline)?.count == 3)
        #expect(viewModel.state.staleSince == nil)
    }

    // MARK: Coming back from a contact's page

    /// The fake recording a visit of Judy Geller's page, as the instance does when it is opened.
    private func visitJudy() {
        let index = harness.monica.settings.dashboards["personal"]?.contacts.firstIndex { $0.id == "judy" }
        if let index {
            harness.monica.settings.dashboards["personal"]?.contacts[index].lastConsultedAt = 1_800_100_000
        }
    }

    @Test func `coming back from a contact's page, Recently viewed shows the instance's new order`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        #expect(viewModel.state.people(.recent) == ["phoebe", "nora", "judy"])
        visitJudy()

        await viewModel.load()

        #expect(viewModel.state.people(.recent) == ["judy", "phoebe", "nora"])
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `coming back, the rows stay shown until the instance answers`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        visitJudy()
        harness.monica.settings.override = { request in
            request.url.query()?.contains("last-viewed") == true ? .delayed(0.3, .failure(.cannotConnectToHost)) : nil
        }

        let load = Task { await viewModel.load() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(viewModel.state.sections[.recent]?.staleSince == nil)
        #expect(viewModel.state.people(.recent) == ["phoebe", "nora", "judy"])
        await load.value

        #expect(viewModel.state.people(.recent) == ["phoebe", "nora", "judy"])
        #expect(viewModel.state.sections[.recent]?.staleSince != nil)
    }

    @Test func `offline, coming back keeps the copy and its order`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()
        await viewModel.load()
        visitJudy()

        await viewModel.load()

        #expect(viewModel.state.people(.recent) == ["phoebe", "nora", "judy"])
        #expect(DashboardSectionKind.allCases.allSatisfy { viewModel.state.sections[$0]?.staleSince == loadedAt })
    }

    @Test func `with no copy, offline a section says why`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.unreachable = true

        await viewModel.load()

        #expect(viewModel.state.sections[.timeline] == .failed(.unreachable))
        #expect(viewModel.state.vault == .failed(.unreachable))
    }

    @Test func `a vault the instance no longer has forgets its sections`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        harness.monica.settings.unreachable = false
        harness.monica.settings.goneVaultIDs = ["personal"]

        await viewModel.load()

        #expect(viewModel.state.vault == .notFound)
        #expect(harness.vaultRepository.cachedVault(id: "personal") == nil)
        #expect(DashboardSectionKind.allCases.allSatisfy { harness.dashboardRepository.cachedSection($0, vaultID: "personal") == nil })
    }

    @Test func `after the session ends, nothing of the dashboard is kept`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        let owner = try #require(harness.sessionManager.session?.copyOwner)

        await harness.sessionManager.logOut()

        // The same session's copy, opened again from the disk, holds nothing.
        let reopened = harness.relaunchedCopy()
        reopened.open(owner: owner, now: harness.clock.now)
        let context = try #require(reopened.context)
        #expect(try context.fetchCount(FetchDescriptor<CachedDashboardSection>()) == 0)
    }
}

private extension DashboardUiState {
    var vaultName: String? {
        if case let .loaded(vault, _) = vault {
            vault.name
        } else {
            nil
        }
    }

    /// The ids of the people a section lists, in order; nil for another section or none loaded.
    func people(_ kind: DashboardSectionKind) -> [String]? {
        guard case let .people(people) = section(kind)?.entries else { return nil }
        return people.map(\.id)
    }

    func section(_ kind: DashboardSectionKind) -> DashboardSection? {
        if case let .loaded(section, _) = sections[kind] {
            section
        } else {
            nil
        }
    }
}
