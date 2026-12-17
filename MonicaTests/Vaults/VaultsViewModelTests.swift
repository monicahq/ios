// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct VaultsViewModelTests {
    private let harness = Harness()

    private func signedIn(with vaults: [FakeMonica.Vault] = FakeMonica.threeVaults) async throws -> VaultsViewModel {
        harness.monica.settings.vaults = vaults
        try await harness.signIn()
        return VaultsViewModel(repository: harness.vaultRepository, avatars: harness.avatarRepository)
    }

    private func names(_ state: VaultsUiState) -> [String]? {
        if case let .loaded(vaults) = state.content {
            vaults.map(\.name)
        } else {
            nil
        }
    }

    @Test func `starts loading`() async throws {
        let viewModel = try await signedIn()

        #expect(viewModel.state == VaultsUiState(content: .loading))
        #expect(!viewModel.state.hasVaults)
    }

    @Test func `shows the vaults`() async throws {
        let viewModel = try await signedIn()

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
        #expect(viewModel.state.hasVaults)
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `an account without vaults shows the empty state`() async throws {
        let viewModel = try await signedIn(with: [])

        await viewModel.load()

        #expect(viewModel.state.content == .loaded([]))
        #expect(!viewModel.state.hasVaults)
    }

    @Test func `a first load that fails says why`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.vaultListFailsAfter = 0

        await viewModel.load()

        #expect(viewModel.state.content == .failed(.unreachable))
    }

    @Test func `trying again loads the list`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.vaultListFailsAfter = 0
        await viewModel.load()
        harness.monica.settings.vaultListFailsAfter = nil

        await viewModel.tryAgain()

        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
    }

    @Test func `reloading shows what changed on the web`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        harness.monica.settings.vaults[2].name = "Office"

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Office"])
    }

    @Test func `a reload that fails keeps the list and says it could not be updated`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.vaultListFailsAfter = 1
        await viewModel.load()

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
        #expect(viewModel.state.refreshFailed)
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `the message goes away when dismissed, or at the next successful load`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.vaultListFailsAfter = 1
        await viewModel.load()
        await viewModel.load()

        viewModel.dismissRefreshMessage()
        #expect(!viewModel.state.refreshFailed)

        await viewModel.load()
        harness.monica.settings.vaultListFailsAfter = nil
        await viewModel.load()
        #expect(!viewModel.state.refreshFailed)
    }

    @Test func `a reload is shown as refreshing while it runs`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        harness.monica.settings.vaultListDelay = 0.3

        let reload = Task { await viewModel.load() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(viewModel.state.isRefreshing)
        await reload.value

        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        await viewModel.load()

        #expect(viewModel.state.content == .loading)
        #expect(harness.sessionManager.state == .signedOut(.ended))
    }

    @Test func `an answer that is not a list is an unexpected answer`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/api/v1/vaults") ? .json(404, "{}") : nil
        }

        await viewModel.load()

        #expect(viewModel.state.content == .failed(.unexpectedAnswer))
    }

    // MARK: The offline copy

    /// The list loaded once, then the instance out of reach and the app relaunched an hour later.
    private func relaunchedOffline() async throws -> (viewModel: VaultsViewModel, loadedAt: Date) {
        let first = try await signedIn()
        await first.load()
        let loadedAt = harness.clock.now
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        let copy = harness.relaunchedCopy()
        let relaunched = harness.relaunched(copy: copy)
        let repository = VaultRepository(sessionManager: relaunched, offlineCopy: copy, now: { [harness] in harness.clock.now })
        return (VaultsViewModel(repository: repository, avatars: AvatarRepository(sessionManager: relaunched, offlineCopy: copy)), loadedAt)
    }

    @Test func `offline, the copy is shown and said not up to date since it was loaded`() async throws {
        let (viewModel, loadedAt) = try await relaunchedOffline()

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
        #expect(viewModel.state.staleSince == loadedAt)
        #expect(!viewModel.state.refreshFailed)
        #expect(!viewModel.state.isRefreshing)
    }

    @Test func `pulling down offline keeps the copy and says it could not be updated`() async throws {
        let (viewModel, loadedAt) = try await relaunchedOffline()
        await viewModel.load()

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
        #expect(viewModel.state.refreshFailed)
        #expect(viewModel.state.staleSince == loadedAt)
    }

    @Test func `back online, the list is updated and no longer said out of date`() async throws {
        let (viewModel, _) = try await relaunchedOffline()
        await viewModel.load()
        harness.monica.settings.unreachable = false
        harness.monica.settings.vaults[2].name = "Office"

        await viewModel.load()

        #expect(names(viewModel.state) == ["Personal", "Family", "Office"])
        #expect(viewModel.state.staleSince == nil)
        #expect(!viewModel.state.refreshFailed)
    }

    @Test func `with no copy, offline still says why with a way to try again`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.unreachable = true

        await viewModel.load()

        #expect(viewModel.state.content == .failed(.unreachable))
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `online, the copy shows at once, then exactly what the instance answered`() async throws {
        let first = try await signedIn()
        await first.load()
        harness.monica.settings.vaults = [
            FakeMonica.Vault(id: "work", name: "Office", colour: "#9a3f2b"),
            FakeMonica.Vault(id: "new", name: "Book club"),
            FakeMonica.Vault(id: "personal", name: "Personal", isDefault: true),
        ]
        harness.monica.settings.vaultListDelay = 0.3
        let viewModel = VaultsViewModel(repository: harness.vaultRepository, avatars: harness.avatarRepository)

        let load = Task { await viewModel.load() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(names(viewModel.state) == ["Personal", "Family", "Work"])
        #expect(viewModel.state.isRefreshing)
        await load.value

        #expect(names(viewModel.state) == ["Office", "Book club", "Personal"])
        #expect(viewModel.state.staleSince == nil)
        #expect(!viewModel.state.isRefreshing)
    }

    // MARK: Photos

    private let photo = Data([0x52, 0x49, 0x46, 0x46])

    /// Two vaults sharing a face: Pam (photo), Dwight (no photo), Jim (photo gone since).
    private var vaultsWithFaces: [FakeMonica.Vault] {
        let pam = FakeMonica.Face(id: "pam", name: "Pam Beesly", photo: photo)
        return [
            FakeMonica.Vault(id: "work", name: "Work", contactCount: 3, faces: [
                pam,
                FakeMonica.Face(id: "dwight", name: "Dwight Schrute"),
                FakeMonica.Face(id: "jim", name: "Jim Halpert", photo: photo, photoGone: true),
            ]),
            FakeMonica.Vault(id: "home", name: "Home", contactCount: 1, faces: [pam]),
        ]
    }

    private func address(_ vault: String, _ contact: String) throws -> URL {
        try url("\(harness.monica.base)/api/v1/vaults/\(vault)/contacts/\(contact)/avatar")
    }

    private var avatarRequests: Int {
        harness.monica.requests.count { $0.url.path().hasSuffix("/avatar") }
    }

    @Test func `the faces shown give the addresses of their photos, once each, in order`() async throws {
        let viewModel = try await signedIn(with: vaultsWithFaces)

        await viewModel.load()

        #expect(try viewModel.state.faceAddresses == [address("work", "pam"), address("work", "jim"), address("home", "pam")])
    }

    @Test func `no photo is asked before the list shows`() async throws {
        let viewModel = try await signedIn(with: vaultsWithFaces)

        await viewModel.loadAvatars()

        #expect(viewModel.state.faceAddresses.isEmpty)
        #expect(avatarRequests == 0)
    }

    @Test func `offline, the faces of the copy show the photos the phone holds`() async throws {
        let first = try await signedIn(with: vaultsWithFaces)
        await first.load()
        await first.loadAvatars()
        harness.clock.advance(by: 7200)
        harness.monica.settings.unreachable = true
        let copy = harness.relaunchedCopy()
        let relaunched = harness.relaunched(copy: copy)
        let repository = VaultRepository(sessionManager: relaunched, offlineCopy: copy, now: { [harness] in harness.clock.now })
        let viewModel = VaultsViewModel(repository: repository, avatars: AvatarRepository(sessionManager: relaunched, offlineCopy: copy))

        await viewModel.load()

        #expect(viewModel.state.staleSince != nil)
        #expect(try viewModel.state.faceAddresses == [address("work", "pam"), address("home", "pam")])
        #expect(try viewModel.state.avatars == [address("work", "pam"): photo, address("home", "pam"): photo])
    }

    @Test func `loads the photos of the faces shown, leaving out those that are gone`() async throws {
        let viewModel = try await signedIn(with: vaultsWithFaces)
        await viewModel.load()

        await viewModel.loadAvatars()

        #expect(try viewModel.state.avatars == [address("work", "pam"): photo, address("home", "pam"): photo])
        #expect(avatarRequests == 3)
    }

    @Test func `photos already shown are not asked again`() async throws {
        let viewModel = try await signedIn(with: vaultsWithFaces)
        await viewModel.load()
        await viewModel.loadAvatars()

        await viewModel.load()
        await viewModel.loadAvatars()

        // Only the photo that is gone is asked again.
        #expect(avatarRequests == 4)
        #expect(viewModel.state.avatars.count == 2)
    }

    @Test func `offline, the copy shows its details with initials and asks no photo`() async throws {
        let viewModel = try await signedIn(with: [FakeMonica.Vault(
            id: "work", name: "Work", contactCount: 1, lastVisitedAt: 1_799_990_000,
            faces: [FakeMonica.Face(id: "pam", name: "Pam Beesly", photo: photo)], upcomingReminderCount: 2
        )])
        await viewModel.load()
        harness.monica.settings.unreachable = true
        let offline = VaultsViewModel(repository: harness.vaultRepository, avatars: harness.avatarRepository)

        await offline.load()
        await offline.loadAvatars()

        guard case let .loaded(vaults) = offline.state.content else {
            Issue.record("The copy is not shown")
            return
        }
        #expect(vaults.first?.faces == [Face(id: "pam", name: "Pam Beesly")])
        #expect(vaults.first?.lastVisitedAt == Date(timeIntervalSince1970: 1_799_990_000))
        #expect(vaults.first?.upcomingReminderCount == 2)
        #expect(offline.state.staleSince != nil)
        #expect(offline.state.faceAddresses.isEmpty)
        #expect(offline.state.avatars.isEmpty)
        #expect(avatarRequests == 0)
    }
}
