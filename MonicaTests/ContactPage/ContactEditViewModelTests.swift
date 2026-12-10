// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    /// Signed in, Chandler and Ross on the pages, and the edit sheet open on `contactID` from the
    /// contact the instance just answered; `isMe` makes them the contact representing the person.
    func editing(_ contactID: String = "chandlerbing", isMe: Bool = false, staleSince: Date? = nil) async throws -> ContactEditViewModel {
        monica.settings.vaults = FakeMonica.threeVaults
        monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        if isMe {
            let name = contactID == "rossgeller" ? "Ross Geller" : "Chandler Bing"
            monica.settings.contactSheets[contactID]?.contact = FakeMonica.contactJSON(id: contactID, name: name, isMe: true)
        }
        try await signIn()
        let content = try await contactPageRepository.part(.contact, vaultID: "personal", contactID: contactID)
        guard case let .contact(summary) = content else { throw ApiError.notFound }
        return ContactEditViewModel(
            vaultID: "personal", contactID: contactID, summary: summary, staleSince: staleSince, repository: contactPageRepository
        )
    }
}

/// How the sheet opens and how it is left. See `specs/014-contact-edit/data-model.md`.
@MainActor
struct ContactEditViewModelTests {
    private let harness = Harness()

    @Test func `the sheet opens with the contact's name, part by part`() async throws {
        let viewModel = try await harness.editing()

        #expect(viewModel.state.name[.firstName] == "Chandler")
        #expect(viewModel.state.name[.lastName] == "Bing")
        #expect(viewModel.state.name[.middleName].isEmpty)
        #expect(viewModel.state.staleSince == nil)
        #expect(!viewModel.state.hasUnsavedChanges)
        #expect(!viewModel.state.canSaveName)
        #expect(viewModel.state.canDelete)
        #expect(viewModel.state.running == nil)
        #expect(viewModel.state.failed == nil)
    }

    @Test func `a copy not up to date opens too, and says since when`() async throws {
        let since = Date(timeIntervalSince1970: 1_700_000_000)

        let viewModel = try await harness.editing(staleSince: since)

        #expect(viewModel.state.staleSince == since)
        #expect(viewModel.state.name[.firstName] == "Chandler")
    }

    @Test func `nothing typed closes at once`() async throws {
        let viewModel = try await harness.editing()

        #expect(viewModel.cancel())
        #expect(!viewModel.state.isConfirmingDiscard)
    }

    @Test func `something typed asks before it is lost`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.nickname, to: "Chan")

        #expect(!viewModel.cancel())
        #expect(viewModel.state.isConfirmingDiscard)

        viewModel.keepEditing()

        #expect(!viewModel.state.isConfirmingDiscard)
        #expect(viewModel.state.name[.nickname] == "Chan")
    }

    @Test func `a change typed back to what it was is no change`() async throws {
        let viewModel = try await harness.editing()
        viewModel.change(.lastName, to: "Bingo")
        viewModel.change(.lastName, to: "Bing ")

        #expect(!viewModel.state.hasUnsavedChanges)
        #expect(viewModel.cancel())
    }

    @Test func `a failure can be dismissed`() async throws {
        let viewModel = try await harness.editing()
        harness.monica.settings.failingContactRoutes = [.delete]
        viewModel.askDelete()
        await viewModel.confirmDelete()
        #expect(viewModel.state.failed != nil)

        viewModel.dismissFailure()

        #expect(viewModel.state.failed == nil)
    }
}
