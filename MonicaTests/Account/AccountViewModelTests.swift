// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct AccountViewModelTests {
    private let harness = Harness()

    private func signedInViewModel() async throws -> AccountViewModel {
        try await harness.signIn()
        return AccountViewModel(
            sessionManager: harness.sessionManager, instanceRepository: harness.repository, checker: harness.checker,
            profiles: harness.profileRepository, certificates: harness.certificates
        )
    }

    @Test func `shows who is signed in, and where`() async throws {
        let viewModel = try await signedInViewModel()

        #expect(viewModel.state == AccountUiState(
            name: "Michael Scott", instanceURL: harness.monica.base, email: "michael.scott@dundermifflin.com"
        ))
    }

    @Test func `the account button shows the initials of the name`() async throws {
        let viewModel = try await signedInViewModel()

        #expect(viewModel.state.initials == "MS")
    }

    @Test func `a name without letters shows no initials`() {
        #expect(AccountUiState(name: "", instanceURL: "https://example.com").initials == nil)
        #expect(AccountUiState(name: "123", instanceURL: "https://example.com").initials == nil)
    }

    @Test func `refreshing shows the name the web has now`() async throws {
        let viewModel = try await signedInViewModel()
        harness.monica.settings.meAfterSignIn = .json(200, """
        {"data":{"attributes":{"first_name":"Pam","last_name":"Beesly","email":"pam@example.com"}}}
        """)

        await viewModel.refresh()

        #expect(viewModel.state.name == "Pam Beesly")
        #expect(viewModel.state.initials == "PB")
    }

    @Test func `refreshing offline says so and stays signed in`() async throws {
        let viewModel = try await signedInViewModel()
        harness.monica.settings.unreachable = true

        await viewModel.refresh()

        #expect(viewModel.state.message == .unreachable)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `refreshing when not allowed says so`() async throws {
        let viewModel = try await signedInViewModel()
        harness.monica.settings.meAfterSignIn = .json(403, #"{"message":"Forbidden."}"#)

        await viewModel.refresh()

        #expect(viewModel.state.message == .notAllowed)
    }

    @Test func `an ended session says nothing here: the welcome screen explains it`() async throws {
        let viewModel = try await signedInViewModel()
        harness.monica.settings.refusesRenewal = true
        harness.clock.advance(by: 3600)

        await viewModel.refresh()

        #expect(viewModel.state.message == nil)
        #expect(harness.sessionManager.state == .signedOut(.ended))
    }

    @Test func `a successful refresh clears the message`() async throws {
        let viewModel = try await signedInViewModel()
        harness.monica.settings.unreachable = true
        await viewModel.refresh()
        harness.monica.settings.unreachable = false

        await viewModel.refresh()

        #expect(viewModel.state.message == nil)
    }

    // MARK: Logging out

    @Test func `log out asks first`() async throws {
        let viewModel = try await signedInViewModel()

        viewModel.askToLogOut()

        #expect(viewModel.state.isConfirmingLogout)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `cancelling keeps the person signed in`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.askToLogOut()

        viewModel.cancelLogOut()

        #expect(!viewModel.state.isConfirmingLogout)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `confirming logs out`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.askToLogOut()

        await viewModel.logOut()

        #expect(harness.sessionManager.state == .signedOut(.loggedOut))
    }

    // MARK: Switching instance

    @Test func `another instance is checked, then switching is confirmed`() async throws {
        let viewModel = try await signedInViewModel()
        let other = FakeMonica()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.base)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.confirmSwitchTo == other.base)
        #expect(harness.sessionManager.session != nil)
        #expect(harness.repository.url == harness.monica.base)
    }

    @Test func `confirming the switch signs out and makes the new instance current`() async throws {
        let viewModel = try await signedInViewModel()
        let other = FakeMonica()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.base)
        await viewModel.saveInstance()

        await viewModel.switchInstance(to: other.base)

        #expect(viewModel.state.confirmSwitchTo == nil)
        #expect(harness.sessionManager.state == .signedOut(.instanceChanged))
        #expect(harness.repository.url == other.base)
        #expect(other.requests.allSatisfy { $0.headers["Authorization"] == nil })
    }

    @Test func `cancelling the switch keeps everything`() async throws {
        let viewModel = try await signedInViewModel()
        let other = FakeMonica()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.base)
        await viewModel.saveInstance()

        viewModel.cancelSwitch()

        #expect(viewModel.state.confirmSwitchTo == nil)
        #expect(harness.sessionManager.session != nil)
        #expect(harness.repository.url == harness.monica.base)
    }

    @Test func `a refused instance leaves the session untouched`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft("not an address")

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .invalidAddress)
        #expect(viewModel.state.sheet?.refusals == 1)
        #expect(viewModel.state.confirmSwitchTo == nil)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `the field reporting the same text keeps the error`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft("not an address")
        await viewModel.saveInstance()

        viewModel.changeDraft("not an address")

        #expect(viewModel.state.sheet?.error == .invalidAddress)
    }

    @Test func `saving the same instance just closes the sheet`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.openInstanceSheet()

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.confirmSwitchTo == nil)
    }

    @Test func `the sheet resets, edits and closes like on the welcome screen`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft("x")

        viewModel.resetDraft()
        #expect(viewModel.state.sheet?.draft == defaultInstanceURL)

        viewModel.dismissInstanceSheet()
        #expect(viewModel.state.sheet == nil)
    }

    // MARK: The settings menu

    @Test func `the menu opens and closes`() async throws {
        let viewModel = try await signedInViewModel()

        viewModel.openMenu()
        #expect(viewModel.state.isMenuOpen)

        viewModel.closeMenu()
        #expect(!viewModel.state.isMenuOpen)
    }

    @Test func `opening Profile closes the menu, and the vaults come back`() async throws {
        let viewModel = try await signedInViewModel()
        viewModel.openMenu()

        viewModel.open(.profile)

        #expect(viewModel.state.page == .profile)
        #expect(!viewModel.state.isMenuOpen)

        viewModel.openMenu()
        viewModel.backToVaults()

        #expect(viewModel.state.page == nil)
        #expect(!viewModel.state.isMenuOpen)
    }

    @Test func `the button shows the photo once the profile has one`() async throws {
        harness.monica.settings.person.photo = Data([7, 8, 9])
        let viewModel = try await signedInViewModel()

        await viewModel.refresh()

        #expect(viewModel.state.photo == Data([7, 8, 9]))
        #expect(viewModel.state.badge == AccountBadge(name: "Michael Scott", photo: Data([7, 8, 9])))
    }

    @Test func `the name and address saved on the profile page show in the menu`() async throws {
        let viewModel = try await signedInViewModel()
        await viewModel.refresh()

        _ = try await harness.profileRepository.saveName(firstName: "Pam", lastName: "Beesly")
        await viewModel.reloadProfile()

        #expect(viewModel.state.name == "Pam Beesly")
        #expect(viewModel.state.email == "michael.scott@dundermifflin.com")
    }

    @Test func `the copy of the profile shows at once, before the instance answers`() async throws {
        try await harness.signIn()
        harness.monica.settings.person.firstName = "Jan"
        _ = try await harness.profileRepository.profile()

        let viewModel = AccountViewModel(
            sessionManager: harness.sessionManager, instanceRepository: harness.repository, checker: harness.checker,
            profiles: harness.profileRepository, certificates: harness.certificates
        )

        #expect(viewModel.state.name == "Jan Scott")
    }

    @Test func `the account button shows the photo the phone holds, from the start and offline`() async throws {
        harness.monica.settings.person.photo = Data([1, 2, 3])
        let first = try await signedInViewModel()
        await first.refresh()
        #expect(first.state.photo == Data([1, 2, 3]))
        harness.clock.advance(by: 7200)
        harness.monica.settings.unreachable = true

        let relaunched = AccountViewModel(
            sessionManager: harness.sessionManager, instanceRepository: harness.repository, checker: harness.checker,
            profiles: harness.profileRepository, certificates: harness.certificates
        )

        #expect(relaunched.state.photo == Data([1, 2, 3]))
    }
}
