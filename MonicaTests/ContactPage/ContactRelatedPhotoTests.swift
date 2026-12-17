// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The photos of the people linked to a contact: when an address is given, what is asked, what stays
/// initials. See `specs/024-relationship-photos/spec.md`.
@MainActor
struct ContactRelatedPhotoTests {
    private let harness = Harness()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func related(_ id: String, hasPhoto: Bool, isPartial: Bool = false) -> Related {
        Related(id: id, name: id.capitalized, isPartial: isPartial, role: "friend", hasPhoto: hasPhoto)
    }

    private func relation(_ other: Related) -> Relation {
        Relation(id: "r-\(other.id)", typeName: "Friend", behaviour: .none, status: .current, other: other, contactHoldsRoleA: true)
    }

    private func state(_ people: [Related], staleSince: Date? = nil, base: String? = "https://monica.test") -> ContactUiState {
        var state = ContactUiState(vaultID: "personal")
        state.photoBase = base
        state.relationships = .loaded(ContactRelationships(relationships: people.map(relation)), staleSince: staleSince)
        return state
    }

    // MARK: State

    @Test func `a face carries the photo's address, from the copy too`() {
        let monica = related("monica", hasPhoto: true)
        let address = "https://monica.test/api/v1/vaults/personal/contacts/monica/avatar"

        #expect(state([monica]).face(of: monica).avatarURL?.absoluteString == address)
        // A copy keeps the photo on the phone: its address is asked of the copy.
        #expect(state([monica], staleSince: now).face(of: monica).avatarURL?.absoluteString == address)
        #expect(state([monica], staleSince: now).relatedAddresses.map(\.absoluteString) == [address])
        // Signed out: nowhere to ask.
        #expect(state([monica], base: nil).face(of: monica).avatarURL == nil)
    }

    @Test func `somebody without a photo, or a partial contact, keeps their initials`() {
        let state = state([])

        #expect(state.face(of: related("joey", hasPhoto: false)).avatarURL == nil)
        #expect(state.face(of: related("jack", hasPhoto: true, isPartial: true)).avatarURL == nil)
        #expect(state.face(of: related("joey", hasPhoto: false)).name == "Joey")
    }

    @Test func `the photos of the people linked are listed once each`() {
        let monica = related("monica", hasPhoto: true)
        let state = state([monica, monica, related("joey", hasPhoto: false), related("ross", hasPhoto: true)])

        #expect(state.relatedAddresses.map(\.absoluteString) == [
            "https://monica.test/api/v1/vaults/personal/contacts/monica/avatar",
            "https://monica.test/api/v1/vaults/personal/contacts/ross/avatar",
        ])
    }

    // MARK: View model

    private func signedIn() async throws -> ContactViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        harness.monica.settings.dashboards = ["personal": FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign)]
        try await harness.signIn()
        return viewModel()
    }

    private func viewModel() -> ContactViewModel {
        ContactViewModel(
            vaultID: "personal",
            contactID: "chandlerbing",
            repository: harness.contactPageRepository,
            avatars: harness.avatarRepository,
            files: harness.contactFileRepository,
            search: harness.searchRepository
        )
    }

    private func monicaAddress() throws -> URL {
        try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/monicageller/avatar")
    }

    @Test func `the photo of a person linked is asked once, however many lines show them`() async throws {
        let viewModel = try await signedIn()
        var dashboard = FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign)
        dashboard.contacts.removeAll { $0.id == "monicageller" }
        dashboard.contacts.append(FakeMonica.Contact(id: "monicageller", name: "Monica Geller", photo: Data("monica".utf8)))
        harness.monica.settings.dashboards["personal"] = dashboard
        await viewModel.load()

        await viewModel.loadAvatars()
        await viewModel.loadAvatars()

        let address = try monicaAddress()
        #expect(viewModel.state.relatedAddresses == [address])
        #expect(viewModel.state.avatars[address] == Data("monica".utf8))
        #expect(harness.monica.requests.count { $0.url.path().hasSuffix("/contacts/monicageller/avatar") } == 1)
    }

    @Test func `a photo that cannot be loaded leaves the initials and the page`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()

        await viewModel.loadAvatars()

        #expect(try viewModel.state.avatars[monicaAddress()] == nil)
        #expect(viewModel.state.relationships.value != nil)
    }

    @Test func `offline, the people linked show the photos the phone holds, from the first state`() async throws {
        let online = try await signedIn()
        var dashboard = FakeMonica.Dashboard(contacts: FakeMonica.peopleOfTheDesign)
        dashboard.contacts.removeAll { $0.id == "monicageller" }
        dashboard.contacts.append(FakeMonica.Contact(id: "monicageller", name: "Monica Geller", photo: Data("monica".utf8)))
        harness.monica.settings.dashboards["personal"] = dashboard
        await online.load()
        await online.loadAvatars()
        harness.clock.advance(by: 7200)
        harness.monica.settings.unreachable = true

        let offline = viewModel()
        await offline.load()

        #expect(offline.state.relationships.value?.relationships.isEmpty == false)
        let address = try monicaAddress()
        #expect(offline.state.relatedAddresses == [address])
        #expect(offline.state.avatars[address] == Data("monica".utf8))
    }
}
