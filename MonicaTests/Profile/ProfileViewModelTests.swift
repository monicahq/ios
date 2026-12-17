// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct ProfileViewModelTests {
    private let harness = Harness()

    private func loadedViewModel() async throws -> ProfileViewModel {
        try await harness.signIn()
        let viewModel = ProfileViewModel(repository: harness.profileRepository)
        await viewModel.load()
        return viewModel
    }

    private var png: Data {
        get throws { try #require(picture(width: 120, height: 120).pngData()) }
    }

    // MARK: Loading

    @Test func `without a copy the page loads, then shows the profile`() async throws {
        try await harness.signIn()
        let viewModel = ProfileViewModel(repository: harness.profileRepository)
        #expect(viewModel.state.profile == nil)

        await viewModel.load()

        #expect(viewModel.state.profile?.name == "Michael Scott")
        #expect(viewModel.state.firstName == "Michael")
        #expect(viewModel.state.lastName == "Scott")
        #expect(viewModel.state.email == "michael.scott@dundermifflin.com")
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `the copy shows at once`() async throws {
        try await harness.signIn()
        _ = try await harness.profileRepository.profile()

        let viewModel = ProfileViewModel(repository: harness.profileRepository)

        #expect(viewModel.state.profile?.firstName == "Michael")
        #expect(viewModel.state.firstName == "Michael")
    }

    @Test func `offline, the copy stays readable and says when it was read`() async throws {
        let viewModel = try await loadedViewModel()
        let readAt = harness.clock.now
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true

        await viewModel.load()

        #expect(viewModel.state.profile?.firstName == "Michael")
        #expect(viewModel.state.staleSince == readAt)
        #expect(viewModel.state.loadError == nil)
    }

    @Test func `offline without a copy, the page says it cannot load`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = ProfileViewModel(repository: harness.profileRepository)

        await viewModel.load()

        #expect(viewModel.state.profile == nil)
        #expect(viewModel.state.loadError == .unreachable)
    }

    @Test func `loading again keeps what is being typed`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.firstName, to: "Mike")

        await viewModel.load()

        #expect(viewModel.state.firstName == "Mike")
        #expect(viewModel.state.email == "michael.scott@dundermifflin.com")
    }

    @Test func `the large photo is read with the profile`() async throws {
        harness.monica.settings.person.photo = Data([4, 5, 6])

        let viewModel = try await loadedViewModel()

        #expect(viewModel.state.photo == Data([4, 5, 6]))
    }

    // MARK: The names

    @Test func `nothing to save until a name changes`() async throws {
        let viewModel = try await loadedViewModel()
        #expect(!viewModel.state.canSaveName)

        viewModel.change(.firstName, to: " Michael ")
        #expect(!viewModel.state.canSaveName)

        viewModel.change(.firstName, to: "Mike")
        #expect(viewModel.state.canSaveName)
    }

    @Test func `saving sends the names trimmed and says so`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.firstName, to: "  Mike ")

        let saved = await viewModel.saveName()

        #expect(saved)
        #expect(harness.monica.settings.person.firstName == "Mike")
        #expect(viewModel.state.firstName == "Mike")
        #expect(viewModel.state.notice == .nameSaved)
        #expect(viewModel.state.running == nil)
        #expect(!viewModel.state.canSaveName)
    }

    @Test func `an empty first name is not sent`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.firstName, to: "   ")

        let saved = await viewModel.saveName()

        #expect(!saved)
        #expect(viewModel.state.fieldErrors[.firstName] == String(localized: "profile_name_required"))
        #expect(harness.monica.settings.person.firstName == "Michael")
    }

    @Test func `a name too long is not sent`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.lastName, to: String(repeating: "a", count: 256))

        let saved = await viewModel.saveName()

        #expect(!saved)
        #expect(viewModel.state.fieldErrors[.lastName] == String(localized: "profile_name_too_long"))
    }

    @Test func `typing again clears the error of the field`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.firstName, to: "")
        await viewModel.saveName()

        viewModel.change(.firstName, to: "M")

        #expect(viewModel.state.fieldErrors[.firstName] == nil)
    }

    @Test func `a refusal of the instance shows under the field, and what was typed stays`() async throws {
        let viewModel = try await loadedViewModel()
        let message = "The first name contains a forbidden word."
        harness.monica.settings.override = { request in
            request.method == "PUT" && request.url.path().hasSuffix("/api/v1/me") ? FakeMonica.refusal("first_name", message) : nil
        }
        viewModel.change(.firstName, to: "Prison Mike")

        let saved = await viewModel.saveName()

        #expect(!saved)
        #expect(viewModel.state.fieldErrors[.firstName] == message)
        #expect(viewModel.state.firstName == "Prison Mike")
    }

    @Test func `offline, saving says so and keeps what was typed`() async throws {
        let viewModel = try await loadedViewModel()
        viewModel.change(.firstName, to: "Mike")
        harness.monica.settings.unreachable = true

        let saved = await viewModel.saveName()

        #expect(!saved)
        #expect(viewModel.state.failure(of: .saveName) == .offline)
        #expect(viewModel.state.firstName == "Mike")

        viewModel.dismissFailure()
        #expect(viewModel.state.failed == nil)
    }

    // MARK: The photo

    @Test func `a picked photo is sent and shown`() async throws {
        let viewModel = try await loadedViewModel()

        let changed = try await viewModel.pickPhoto(png)

        #expect(changed)
        #expect(viewModel.state.profile?.hasPhoto == true)
        #expect(viewModel.state.photo != nil)
        #expect(viewModel.state.notice == .photoSaved)
        #expect(viewModel.state.running == nil)
    }

    @Test func `a picture that cannot be read is not sent`() async throws {
        let viewModel = try await loadedViewModel()

        let changed = await viewModel.pickPhoto(Data("nope".utf8))

        #expect(!changed)
        #expect(viewModel.state.fieldErrors[.photo] == String(localized: "profile_photo_unreadable"))
        #expect(!harness.monica.requests.contains { $0.url.path().hasSuffix("/me/photo") })
    }

    @Test func `a picture the library cannot give says so`() async throws {
        let viewModel = try await loadedViewModel()

        viewModel.photoPickFailed()

        #expect(viewModel.state.fieldErrors[.photo] == String(localized: "profile_photo_unreadable"))
    }

    @Test func `when uploads stop meanwhile, the page stops offering them`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.person.uploadsAvailable = false

        let changed = try await viewModel.pickPhoto(png)

        #expect(!changed)
        #expect(viewModel.state.profile?.uploadsAvailable == false)
        #expect(!viewModel.state.canChoosePhoto)
        #expect(viewModel.state.fieldErrors[.photo] == String(localized: "profile_uploads_unavailable"))
    }

    @Test func `the photo is removed only once confirmed`() async throws {
        harness.monica.settings.person.photo = Data([1])
        let viewModel = try await loadedViewModel()

        viewModel.askRemovePhoto()
        #expect(viewModel.state.isConfirmingPhotoRemoval)
        viewModel.cancelRemovePhoto()
        #expect(!viewModel.state.isConfirmingPhotoRemoval)
        #expect(harness.monica.settings.person.photo != nil)

        viewModel.askRemovePhoto()
        let changed = await viewModel.confirmRemovePhoto()

        #expect(changed)
        #expect(harness.monica.settings.person.photo == nil)
        #expect(viewModel.state.photo == nil)
        #expect(viewModel.state.profile?.hasPhoto == false)
        #expect(viewModel.state.notice == .photoRemoved)
    }

    @Test func `without a photo there is nothing to remove`() async throws {
        let viewModel = try await loadedViewModel()

        viewModel.askRemovePhoto()

        #expect(!viewModel.state.isConfirmingPhotoRemoval)
    }

    // MARK: Offline

    @Test func `offline journey: the copy shows with its date, writes wait, the session end erases it`() async throws {
        let online = try await loadedViewModel()
        let readAt = harness.clock.now
        #expect(online.state.profile?.firstName == "Michael")
        harness.clock.advance(by: 86400)
        harness.monica.settings.unreachable = true

        let offline = ProfileViewModel(repository: harness.profileRepository)
        await offline.load()
        #expect(offline.state.profile?.firstName == "Michael")
        #expect(offline.state.staleSince == readAt)

        offline.change(.firstName, to: "Mike")
        #expect(await !offline.saveName())
        #expect(offline.state.failure(of: .saveName) == .offline)
        #expect(offline.state.firstName == "Mike")

        await harness.sessionManager.logOut()

        #expect(harness.profileRepository.cached() == nil)
        #expect(ProfileViewModel(repository: harness.profileRepository).state.profile == nil)
    }

    @Test func `offline, the page shows the photo the phone holds`() async throws {
        harness.monica.settings.person.photo = Data([4, 5])
        let first = try await loadedViewModel()
        #expect(first.state.photo == Data([4, 5]))
        harness.clock.advance(by: 7200)
        harness.monica.settings.unreachable = true

        let viewModel = ProfileViewModel(repository: harness.profileRepository)
        await viewModel.load()

        #expect(viewModel.state.photo == Data([4, 5]))
        #expect(viewModel.state.staleSince != nil)
    }
}
