// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The Preferences page without a connection: the copy stays readable and nothing is sent.
@MainActor
struct PreferencesViewModelOfflineTests {
    private let harness = Harness()

    private func viewModel() -> PreferencesViewModel {
        PreferencesViewModel(repository: harness.profileRepository, deviceTimeZone: { "Asia/Tokyo" })
    }

    private func loadedViewModel() async throws -> PreferencesViewModel {
        try await harness.signIn()
        let viewModel = viewModel()
        await viewModel.load()
        return viewModel
    }

    private func offlineViewModel() async throws -> PreferencesViewModel {
        _ = try await loadedViewModel()
        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        let viewModel = viewModel()
        await viewModel.load()
        return viewModel
    }

    @Test func `offline, the copy stays readable and says when it was read`() async throws {
        let readAt = harness.clock.now
        let viewModel = try await offlineViewModel()

        #expect(viewModel.state.staleSince == readAt)
        #expect(viewModel.state.preferences?.timezone == "Europe/Paris")
        #expect(viewModel.state.currentLanguage?.label == "English")
        #expect(viewModel.state.loadError == nil)
    }

    @Test func `offline, every change is disabled and nothing is sent`() async throws {
        let viewModel = try await offlineViewModel()
        let sent = harness.monica.requests.count

        viewModel.openSheet(.timeFormat)
        await viewModel.choose(.timeFormat(.twelve))
        await viewModel.setVaultList(false)
        await viewModel.useDevice()

        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.preferences?.timeFormat == .twentyFour)
        #expect(viewModel.state.preferences?.showsVaultList == true)
        #expect(viewModel.state.formatsBlock == .offline)
        #expect(viewModel.state.onlineBlock == .offline)
        #expect(harness.monica.requests.count == sent)
    }

    @Test func `back online, trying again shows the instance's values`() async throws {
        let viewModel = try await offlineViewModel()
        harness.monica.settings.unreachable = false
        harness.monica.settings.person.timezone = "Europe/Madrid"

        await viewModel.load()

        #expect(viewModel.state.staleSince == nil)
        #expect(viewModel.state.preferences?.timezone == "Europe/Madrid")
        #expect(viewModel.state.place == "Madrid, Spain")
    }

    @Test func `the copy of the preferences is erased with the session`() async throws {
        _ = try await loadedViewModel()

        await harness.sessionManager.logOut()

        #expect(harness.profileRepository.cached() == nil)
        #expect(viewModel().state.preferences == nil)
    }
}
