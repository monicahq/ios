// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The changes confirmed with the password: the address and the deletion of the account.
@MainActor
struct ProfileViewModelPasswordTests {
    private let harness = Harness()

    private func loadedViewModel() async throws -> ProfileViewModel {
        try await harness.signIn()
        let viewModel = ProfileViewModel(repository: harness.profileRepository)
        await viewModel.load()
        return viewModel
    }

    // MARK: The address

    @Test func `a new address asks for the password first`() async throws {
        let viewModel = try await loadedViewModel()
        #expect(!viewModel.state.canSaveEmail)
        viewModel.change(.email, to: "mscott@example.com")

        viewModel.askEmailChange()

        #expect(viewModel.state.isAskingPassword)
        #expect(!harness.monica.requests.contains { $0.url.path().hasSuffix("/me/email") })
    }

    @Test func `the address changes with the right password, which is then forgotten`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.email, to: " MScott@Example.com ")
        viewModel.askEmailChange()
        viewModel.change(.password, to: "secret")
        viewModel.passwordPromptClosed()
        #expect(viewModel.state.password == "secret")

        let changed = await viewModel.confirmPassword()

        #expect(changed)
        #expect(harness.monica.settings.person.email == "mscott@example.com")
        #expect(viewModel.state.profile?.emailVerified == false)
        #expect(viewModel.state.notice == .emailSent("mscott@example.com"))
        #expect(viewModel.state.password.isEmpty)
        #expect(!viewModel.state.isAskingPassword)
    }

    @Test func `a wrong password asks again and changes nothing`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.email, to: "mscott@example.com")
        viewModel.askEmailChange()
        viewModel.change(.password, to: "wrong")

        let changed = await viewModel.confirmPassword()

        #expect(!changed)
        #expect(viewModel.state.isAskingPassword)
        #expect(viewModel.state.fieldErrors[.password] != nil)
        #expect(viewModel.state.password.isEmpty)
        #expect(viewModel.state.email == "mscott@example.com")
        #expect(harness.monica.settings.person.email == "michael.scott@dundermifflin.com")
    }

    @Test func `an address already taken is said under the field`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.email, to: "dwight.schrute@dundermifflin.com")
        viewModel.askEmailChange()
        viewModel.change(.password, to: "secret")

        let changed = await viewModel.confirmPassword()

        #expect(!changed)
        #expect(viewModel.state.fieldErrors[.email] == "The email has already been taken.")
        #expect(viewModel.state.password.isEmpty)
    }

    @Test func `cancelling the prompt forgets the password`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.email, to: "mscott@example.com")
        viewModel.askEmailChange()
        viewModel.change(.password, to: "secret")

        viewModel.cancelPasswordPrompt()

        #expect(!viewModel.state.isAskingPassword)
        #expect(viewModel.state.password.isEmpty)
    }

    @Test func `without a password, the address cannot be changed nor the account deleted`() async throws {
        harness.monica.settings.person.password = nil
        let viewModel = try await loadedViewModel()
        viewModel.change(.email, to: "mscott@example.com")

        viewModel.askEmailChange()
        viewModel.askDelete()

        #expect(!viewModel.state.canChangeEmail)
        #expect(!viewModel.state.isAskingPassword)
        #expect(!viewModel.state.isDeleting)
    }

    // MARK: Deleting the account

    @Test func `deleting the account with the password ends the session`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.askDelete()
        #expect(viewModel.state.isDeleting)
        #expect(!viewModel.state.canConfirmPassword)
        viewModel.change(.password, to: "secret")

        await viewModel.confirmDelete()

        #expect(viewModel.state.deleted)
        #expect(viewModel.state.password.isEmpty)
        #expect(harness.monica.settings.person.isDeleted)
        #expect(harness.sessionManager.state == .signedOut(.accountDeleted))
    }

    @Test func `a wrong password keeps the account and says so in the sheet`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.askDelete()
        viewModel.change(.password, to: "wrong")

        await viewModel.confirmDelete()

        #expect(!viewModel.state.deleted)
        #expect(viewModel.state.isDeleting)
        #expect(viewModel.state.fieldErrors[.password] == "That is not the right password.")
        #expect(viewModel.state.password.isEmpty)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `when the instance cannot delete now, the sheet says why`() async throws {
        let viewModel = try await loadedViewModel()
        let message = "Stripe could not be reached. Nothing was deleted."
        harness.monica.settings.override = { request in
            request.method == "DELETE" && request.url.path().hasSuffix("/api/v1/me") ? FakeMonica.refusal("account", message) : nil
        }
        viewModel.askDelete()
        viewModel.change(.password, to: "secret")

        await viewModel.confirmDelete()

        #expect(viewModel.state.failure(of: .deleteAccount) == .refused(message))
        #expect(!viewModel.state.deleted)
    }

    @Test func `cancelling closes the sheet and forgets everything typed`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.unreachable = true
        viewModel.askDelete()
        viewModel.change(.password, to: "secret")
        await viewModel.confirmDelete()
        #expect(viewModel.state.failure(of: .deleteAccount) == .offline)

        viewModel.cancelDelete()

        #expect(!viewModel.state.isDeleting)
        #expect(viewModel.state.password.isEmpty)
        #expect(viewModel.state.failed == nil)
    }
}
