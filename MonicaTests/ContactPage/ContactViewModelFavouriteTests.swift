// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The star of a contact's page: every `FavouriteChange` and each way a change can fail. See
/// `specs/012-contact-favorite/data-model.md`.
@MainActor
struct ContactViewModelFavouriteTests {
    private let harness = Harness()

    private func signedIn(contactID: String) async throws -> ContactViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        harness.monica.settings.dashboards = ["personal": FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign)]
        try await harness.signIn()
        return viewModel(contactID: contactID)
    }

    private func viewModel(contactID: String) -> ContactViewModel {
        ContactViewModel(
            vaultID: "personal",
            contactID: contactID,
            repository: harness.contactPageRepository,
            avatars: harness.avatarRepository,
            files: harness.contactFileRepository,
            search: harness.searchRepository
        )
    }

    private func loaded(_ contactID: String) async throws -> ContactViewModel {
        let viewModel = try await signedIn(contactID: contactID)
        await viewModel.load()
        return viewModel
    }

    private var putCount: Int {
        harness.monica.requests.count { $0.method == "PUT" }
    }

    // MARK: Confirmed

    @Test func `nothing is asked before the star is tapped`() async throws {
        let viewModel = try await loaded("rossgeller")

        #expect(viewModel.state.favourite == nil)
        #expect(!viewModel.state.isSavingFavourite)
        #expect(putCount == 0)
    }

    @Test func `the star marks a contact as a favourite`() async throws {
        let viewModel = try await loaded("rossgeller")

        await viewModel.toggleFavourite()

        #expect(viewModel.state.contact.value?.isFavourite == true)
        #expect(viewModel.state.contact.isFresh)
        #expect(viewModel.state.favourite == .done(isFavourite: true))
    }

    @Test func `the star takes the mark off a favourite`() async throws {
        let viewModel = try await loaded("chandlerbing")

        await viewModel.toggleFavourite()

        #expect(viewModel.state.contact.value?.isFavourite == false)
        #expect(viewModel.state.favourite == .done(isFavourite: false))
    }

    @Test func `one change at a time`() async throws {
        let viewModel = try await loaded("rossgeller")

        async let first: Void = viewModel.toggleFavourite()
        async let second: Void = viewModel.toggleFavourite()
        _ = await (first, second)

        #expect(putCount == 1)
        #expect(viewModel.state.contact.value?.isFavourite == true)
    }

    @Test func `a tap before the contact is known does nothing`() async throws {
        let viewModel = try await signedIn(contactID: "rossgeller")

        await viewModel.toggleFavourite()

        #expect(putCount == 0)
        #expect(viewModel.state.favourite == nil)
    }

    @Test func `a refresh keeps the result of a change`() async throws {
        let viewModel = try await loaded("rossgeller")
        await viewModel.toggleFavourite()

        await viewModel.load()

        #expect(viewModel.state.favourite == .done(isFavourite: true))
        #expect(viewModel.state.contact.value?.isFavourite == true)
    }

    @Test func `the change shows after a relaunch offline`() async throws {
        let online = try await loaded("rossgeller")
        await online.toggleFavourite()
        harness.monica.settings.unreachable = true

        let offline = viewModel(contactID: "rossgeller")
        await offline.load()

        #expect(offline.state.contact.value?.isFavourite == true)
        #expect(offline.state.contact.staleSince != nil)
    }

    // MARK: Failures

    @Test func `offline, the star keeps its state and says why`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.failingContactRoutes = [.favourite]

        await viewModel.toggleFavourite()

        #expect(viewModel.state.favourite == .failed(.offline))
        #expect(viewModel.state.contact.value?.isFavourite == false)
        #expect(!viewModel.state.isSavingFavourite)
    }

    @Test func `offline with the copy shown, the change is tried and fails`() async throws {
        _ = try await loaded("rossgeller")
        harness.monica.settings.unreachable = true
        let viewModel = viewModel(contactID: "rossgeller")
        await viewModel.load()

        await viewModel.toggleFavourite()

        #expect(viewModel.state.favourite == .failed(.offline))
        #expect(viewModel.state.contact.value?.isFavourite == false)
        #expect(viewModel.state.contact.staleSince != nil)
    }

    @Test func `a contact gone meanwhile is not found and forgotten`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.contactSheets["rossgeller"] = nil

        await viewModel.toggleFavourite()

        #expect(viewModel.state.contact == .notFound)
        #expect(viewModel.state.favourite == nil)
        #expect(harness.contactPageRepository.cachedPart(.contact, vaultID: "personal", contactID: "rossgeller") == nil)
    }

    @Test func `an ended session says nothing here`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        await viewModel.toggleFavourite()

        #expect(viewModel.state.favourite == nil)
    }

    @Test func `an error of the instance says the favourite could not be changed`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.override = { request in
            request.method == "PUT" ? .json(500, #"{"message":"Server Error"}"#) : nil
        }

        await viewModel.toggleFavourite()

        guard case .failed(.other) = viewModel.state.favourite else {
            Issue.record("Expected another failure, got \(String(describing: viewModel.state.favourite))")
            return
        }
        #expect(viewModel.state.contact.value?.isFavourite == false)
    }

    @Test func `a refusal says the favourite could not be changed`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.override = { request in
            request.method == "PUT" ? .json(422, #"{"message":"No.","errors":{"favourite":["No."]}}"#) : nil
        }

        await viewModel.toggleFavourite()

        #expect(viewModel.state.favourite == .failed(.other(.unexpectedAnswer)))
    }

    @Test func `the message is dismissed`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.failingContactRoutes = [.favourite]
        await viewModel.toggleFavourite()

        viewModel.dismissFavouriteMessage()

        #expect(viewModel.state.favourite == nil)
    }

    @Test func `a new tap after a failure tries again`() async throws {
        let viewModel = try await loaded("rossgeller")
        harness.monica.settings.failingContactRoutes = [.favourite]
        await viewModel.toggleFavourite()
        harness.monica.settings.failingContactRoutes = []

        await viewModel.toggleFavourite()

        #expect(viewModel.state.favourite == .done(isFavourite: true))
    }

    // MARK: The other screens

    @Test func `the list and its favourites follow the mark`() async throws {
        let viewModel = try await loaded("rossgeller")

        await viewModel.toggleFavourite()
        let marked = try await harness.contactRepository.page(vaultID: "personal", filter: .favourites, page: 1)
        await viewModel.toggleFavourite()
        let unmarked = try await harness.contactRepository.page(vaultID: "personal", filter: .favourites, page: 1)

        #expect(marked.rows.contains { $0.id == "rossgeller" && $0.isFavourite })
        #expect(!unmarked.rows.contains { $0.id == "rossgeller" })
    }
}
