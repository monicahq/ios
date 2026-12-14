// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct ContactViewModelTests {
    private let harness = Harness()

    /// Signed in to the three vaults of the fake, holding the design's two contacts, Chandler with
    /// a photo.
    private func signedIn(contactID: String = "chandlerbing") async throws -> ContactViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        harness.monica.settings.dashboards = [
            "personal": FakeMonica.Dashboard(contacts: [FakeMonica.Contact(
                id: "chandlerbing",
                name: "Chandler Bing",
                photo: Data("chandler".utf8)
            )]),
        ]
        try await harness.signIn()
        return viewModel(contactID: contactID)
    }

    private func viewModel(contactID: String = "chandlerbing") -> ContactViewModel {
        ContactViewModel(
            vaultID: "personal",
            contactID: contactID,
            repository: harness.contactPageRepository,
            avatars: harness.avatarRepository,
            files: harness.contactFileRepository,
            search: harness.searchRepository
        )
    }

    /// Loaded online once, then offline, with a new view model as after a relaunch: the date the
    /// copy was made.
    private func offlineAfterLoading() async throws -> (ContactViewModel, Date) {
        let online = try await signedIn()
        await online.load()
        let loadedAt = harness.clock.now
        harness.clock.advance(by: 600)
        harness.monica.settings.unreachable = true
        return (viewModel(), loadedAt)
    }

    // MARK: The contact

    @Test func `starts loading every part, on Overview, every reminder shown`() async throws {
        let state = try await signedIn().state

        #expect(state.contact == .loading)
        #expect(state.pages == .loading && state.reminders == .loading && state.relationships == .loading)
        #expect(state.groups == .loading && state.timeline == .loading)
        #expect(state.tab == .overview)
        #expect(state.reminderFilter == .all)
        #expect(state.vaultID == "personal")
    }

    @Test func `shows every part of the contact`() async throws {
        let viewModel = try await signedIn()

        await viewModel.load()

        let state = viewModel.state
        #expect(state.contact.value?.name == "Chandler Bing")
        #expect(state.pages.value?.pages.count == 3)
        #expect(state.reminders.value?.dates.count == 4)
        #expect(state.relationships.value?.total == 7)
        #expect(state.groups.value?.memberships.count == 3)
        #expect(state.timeline.value?.total == 6)
        #expect(state.staleSince == nil)
        #expect(state.photoBase == harness.monica.base)
    }

    @Test func `every part is asked at once`() async throws {
        let viewModel = try await signedIn()

        await viewModel.load()

        let paths = harness.monica.requests.map { $0.url.path() }
        for route in [
            "/contacts/chandlerbing",
            "/pages",
            "/reminder-occurrences",
            "/reminders",
            "/relationships",
            "/groups",
            "/life-events",
        ] {
            #expect(paths.contains { $0.hasSuffix(route) })
        }
        #expect(paths.contains { $0.hasSuffix("/api/v1/relationship-types") })
    }

    @Test func `a contact deleted meanwhile is not found, and its kept parts are forgotten`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        harness.monica.settings.unreachable = false
        harness.monica.settings.contactSheets["chandlerbing"] = nil

        await viewModel.load()

        #expect(viewModel.state.contact == .notFound)
        #expect(ContactPart.allCases.allSatisfy {
            harness.contactPageRepository.cachedPart($0, vaultID: "personal", contactID: "chandlerbing") == nil
        })
    }

    @Test func `with no copy, offline the contact says why, and trying again loads it`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.unreachable = true
        await viewModel.load()
        #expect(viewModel.state.contact == .failed(.unreachable))
        #expect(viewModel.state.timeline == .failed(.unreachable))
        harness.monica.settings.unreachable = false

        await viewModel.tryAgain()

        #expect(viewModel.state.contact.value?.name == "Chandler Bing")
        #expect(viewModel.state.timeline.value != nil)
    }

    @Test func `a refusal is an unexpected answer`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/contacts/chandlerbing") ? .json(422, #"{"message":"No."}"#) : nil
        }

        await viewModel.load()

        #expect(viewModel.state.contact == .failed(.unexpectedAnswer))
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        await viewModel.load()

        #expect(viewModel.state.contact == .loading)
        #expect(viewModel.state.pages == .loading)
    }

    @Test func `the photo of the face is asked only online`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()

        await viewModel.loadAvatars()

        let address = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/chandlerbing/avatar")
        #expect(viewModel.state.faceAddresses == [address])
        #expect(viewModel.state.avatars[address] == Data("chandler".utf8))
    }

    @Test func `the photos of the people linked are asked once each, and one that is gone keeps the initials`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.dashboards["personal"]?.contacts.append(
            FakeMonica.Contact(id: "monicageller", name: "Monica Geller", photo: Data("monica".utf8))
        )
        await viewModel.load()

        await viewModel.loadAvatars()

        let monica = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/monicageller/avatar")
        #expect(viewModel.state.relatedAddresses == [monica])
        #expect(viewModel.state.avatars[monica] == Data("monica".utf8))
        #expect(harness.monica.requests.filter { $0.url.path().hasSuffix("/contacts/monicageller/avatar") }.count == 1)
    }

    @Test func `a photo of a person linked that cannot be loaded leaves the initials and the page`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()

        await viewModel.loadAvatars()

        let monica = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/monicageller/avatar")
        #expect(viewModel.state.avatars[monica] == nil)
        #expect(viewModel.state.relationships.value != nil)
        #expect(viewModel.state.face(of: Related(id: "monicageller", name: "Monica Geller", isPartial: false, role: nil)).name == "Monica Geller")
    }

    @Test func `offline, the people linked show initials from the copy, which keeps no photo address`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()

        await viewModel.load()

        #expect(viewModel.state.relationships.value?.relationships.isEmpty == false)
        #expect(viewModel.state.relatedAddresses.isEmpty)
    }

    // MARK: The parts

    @Test func `one part failing leaves the others shown, and trying again loads only it`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.failingContactRoutes = [.groups]
        await viewModel.load()
        #expect(viewModel.state.groups == .failed(.unreachable))
        #expect(viewModel.state.timeline.value != nil)
        harness.monica.settings.failingContactRoutes = []
        let asked = harness.monica.requests.count

        await viewModel.retry(.groups)

        #expect(viewModel.state.groups.value?.memberships.count == 3)
        #expect(harness.monica.requests.count == asked + 1)
    }

    @Test func `groups switched off leave the block out`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.groupsOff = true

        await viewModel.load()

        #expect(viewModel.state.groups == .unavailable)
        #expect(viewModel.state.contact.value != nil)
    }

    @Test func `a part refused fails as an unexpected answer`() async throws {
        let viewModel = try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/pages") ? .json(422, #"{"message":"No."}"#) : nil
        }

        await viewModel.load()

        #expect(viewModel.state.pages == .failed(.unexpectedAnswer))
        #expect(viewModel.state.contact.value != nil)
    }

    @Test func `choosing a tab and a filter`() async throws {
        let viewModel = try await signedIn()

        viewModel.select(.relationships)
        viewModel.filter(.overdue)

        #expect(viewModel.state.tab == .relationships)
        #expect(viewModel.state.reminderFilter == .overdue)
    }

    @Test func `no app for an action says so once, until dismissed`() async throws {
        let viewModel = try await signedIn()

        viewModel.noAppFor(.mail)
        #expect(viewModel.state.notice == .noApp)

        viewModel.dismissNotice()
        #expect(viewModel.state.notice == nil)
    }

    // MARK: Offline

    @Test func `offline, every part opens from the copy, said not up to date`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()

        await viewModel.load()

        let state = viewModel.state
        #expect(state.contact.value?.name == "Chandler Bing")
        #expect(state.pages.staleSince == loadedAt)
        #expect(state.timeline.staleSince == loadedAt)
        #expect(state.staleSince == loadedAt)
        #expect(state.faceAddresses.isEmpty)
    }

    @Test func `offline, a part never kept says why, alone`() async throws {
        let online = try await signedIn()
        harness.monica.settings.failingContactRoutes = [.lifeEvents]
        await online.load()
        harness.monica.settings.failingContactRoutes = []
        harness.monica.settings.unreachable = true

        let viewModel = viewModel()
        await viewModel.load()

        #expect(viewModel.state.timeline == .failed(.unreachable))
        #expect(viewModel.state.contact.value != nil)
        #expect(viewModel.state.pages.value != nil)
    }

    @Test func `the copy shows at once, before the instance answers`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()
        harness.monica.settings.unreachable = false
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/pages") ? .delayed(0.3, .failure(.cannotConnectToHost)) : nil
        }

        let load = Task { await viewModel.load() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(viewModel.state.pages.value?.pages.count == 3)
        await load.value

        #expect(viewModel.state.pages.staleSince == loadedAt)
        #expect(viewModel.state.contact.staleSince == nil)
        #expect(viewModel.state.staleSince == loadedAt)
    }

    @Test func `back online, the answers replace the copy`() async throws {
        let (viewModel, _) = try await offlineAfterLoading()
        await viewModel.load()
        #expect(viewModel.state.staleSince != nil)
        harness.monica.settings.unreachable = false
        harness.monica.settings.contactSheets["chandlerbing"]?.lifeEvents.removeLast()

        await viewModel.load()

        #expect(viewModel.state.timeline.value?.total == 5)
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `a stale line already shown stays until the instance answers`() async throws {
        let (viewModel, loadedAt) = try await offlineAfterLoading()
        await viewModel.load()

        await viewModel.load()

        #expect(viewModel.state.staleSince == loadedAt)
    }

    @Test func `after the session ends, nothing of the page is kept`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        let owner = try #require(harness.sessionManager.session?.copyOwner)

        await harness.sessionManager.logOut()

        let reopened = harness.relaunchedCopy()
        reopened.open(owner: owner, now: harness.clock.now)
        let context = try #require(reopened.context)
        #expect(try context.fetchCount(FetchDescriptor<CachedContactPart>()) == 0)
    }

    // MARK: Editing

    @Test func `Edit opens only once the contact is known`() async throws {
        let viewModel = try await signedIn()
        #expect(viewModel.makeEditor() == nil)

        await viewModel.load()
        let editor = try #require(viewModel.makeEditor())

        #expect(editor.state.summary == viewModel.state.contact.value)
        #expect(editor.state.staleSince == nil)
    }

    @Test func `offline, Edit opens from the copy and says since when`() async throws {
        let (viewModel, copiedAt) = try await offlineAfterLoading()
        await viewModel.load()

        let editor = try #require(viewModel.makeEditor())

        #expect(editor.state.staleSince == copiedAt)
        #expect(editor.state.name[.firstName] == "Chandler")
    }

    @Test func `the page shows the contact a change answered`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()
        let editor = try #require(viewModel.makeEditor())
        editor.change(.lastName, to: "Bong")
        let summary = try #require(await editor.saveName())

        viewModel.apply(summary)

        #expect(viewModel.state.contact == .loaded(summary, staleSince: nil))
        #expect(viewModel.state.contact.value?.name == "Chandler Bong")
    }
}
