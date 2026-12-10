// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct PreferencesViewModelTests {
    private let harness = Harness()

    private func viewModel(deviceTimeZone: String = "Asia/Tokyo") -> PreferencesViewModel {
        PreferencesViewModel(repository: harness.profileRepository, deviceTimeZone: { deviceTimeZone })
    }

    private func loadedViewModel(
        hasPreferencesAPI: Bool = true,
        deviceTimeZone: String = "Asia/Tokyo"
    ) async throws -> PreferencesViewModel {
        harness.monica.settings.person.hasPreferencesAPI = hasPreferencesAPI
        try await harness.signIn()
        let viewModel = viewModel(deviceTimeZone: deviceTimeZone)
        await viewModel.load()
        return viewModel
    }

    private var person: FakeMonica.Person {
        harness.monica.settings.person
    }

    // MARK: Loading

    @Test func `without a copy the page loads, then shows the preferences and the lists`() async throws {
        try await harness.signIn()
        let viewModel = viewModel()
        #expect(viewModel.state.preferences == nil)

        await viewModel.load()

        #expect(viewModel.state.preferences?.timezone == "Europe/Paris")
        #expect(viewModel.state.languages.map(\.code) == ["de_DE", "en", "fr_FR"])
        #expect(viewModel.state.zones.count == FakeMonica.timezones.count)
        #expect(viewModel.state.currentLanguage?.code == "en")
        #expect(viewModel.state.place == "Paris, France")
        #expect(viewModel.state.isAvailable)
        #expect(viewModel.state.staleSince == nil)
    }

    @Test func `the copy shows at once, with what describes it`() async throws {
        _ = try await loadedViewModel()

        let reopened = viewModel()

        #expect(reopened.state.preferences?.timezone == "Europe/Paris")
        #expect(reopened.state.currentLanguage?.label == "English")
        #expect(reopened.state.place == "Paris, France")
    }

    @Test func `an older instance shows its values, and only what it can change`() async throws {
        let viewModel = try await loadedViewModel(hasPreferencesAPI: false)

        #expect(viewModel.state.preferences?.timezone == "Europe/Paris")
        #expect(viewModel.state.languages.isEmpty)
        #expect(viewModel.state.formatsBlock == .outdated)
        #expect(viewModel.state.canChangeVaultList && viewModel.state.canUseDevice)
        #expect(!harness.monica.requests.contains { $0.url.path().hasSuffix("/api/v1/languages") })
    }

    @Test func `a list answering 404 means an older instance`() async throws {
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/api/v1/timezones") ? .json(404, #"{"message":"Not found."}"#) : nil
        }

        let viewModel = try await loadedViewModel()

        #expect(viewModel.state.listsMissing)
        #expect(viewModel.state.formatsBlock == .outdated)
    }

    @Test func `a list the instance fails to send keeps the rest usable`() async throws {
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/api/v1/languages") ? .json(500, #"{"message":"Server Error"}"#) : nil
        }

        let viewModel = try await loadedViewModel()
        viewModel.openSheet(.language)

        #expect(!viewModel.state.listsMissing)
        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.block(of: .language) == .listMissing)
        #expect(viewModel.state.canOpen(.timeFormat))
        #expect(viewModel.state.canSearch)
    }

    @Test func `nothing kept and the instance unreachable says so`() async throws {
        try await harness.signIn()
        harness.monica.settings.unreachable = true
        let viewModel = viewModel()

        await viewModel.load()

        #expect(viewModel.state.preferences == nil)
        #expect(viewModel.state.loadError == .unreachable)
    }

    // MARK: Language and formats

    @Test func `a row opens its choices, and closes them`() async throws {
        let viewModel = try await loadedViewModel()

        viewModel.openSheet(.dateFormat)
        #expect(viewModel.state.sheet == .dateFormat)

        viewModel.closeSheet()
        #expect(viewModel.state.sheet == nil)
    }

    @Test func `each choice is saved at once`() async throws {
        let viewModel = try await loadedViewModel()

        for change: PreferencesChange in [
            .locale("fr_FR"), .timeFormat(.twelve), .dateFormat(.yearFirst), .numberFormat(.dotComma), .readableAddresses(false),
        ] {
            viewModel.openSheet(.language)
            await viewModel.choose(change)
            #expect(viewModel.state.notice == .preferencesSaved)
            #expect(viewModel.state.sheet == nil)
            #expect(viewModel.state.running == nil)
        }

        #expect(person.locale == "fr_FR")
        #expect(person.timeFormat == "12")
        #expect(person.dateFormat == "Y-m-d")
        #expect(person.numberFormat == "dot_comma")
        #expect(!person.usesReadableAddresses)
        #expect(viewModel.state.preferences == AccountPreferences(
            locale: "fr_FR", timeFormat: .twelve, dateFormat: .yearFirst, numberFormat: .dotComma, usesReadableAddresses: false,
            showsVaultList: true, timezone: "Europe/Paris",
            language: viewModel.state.languages.first { $0.code == "fr_FR" },
            zone: viewModel.state.zones.first { $0.timezone == "Europe/Paris" }
        ))
    }

    @Test func `the preview follows a saved change`() async throws {
        let viewModel = try await loadedViewModel()
        let noon = Date(timeIntervalSince1970: 1_796_904_000) // 2026-12-10 12:00 UTC, 13:00 in Paris

        await viewModel.choose(.dateFormat(.yearFirst))

        #expect(viewModel.state.preview(at: noon) == "It is 13:00 on 2026-12-10 where you are, in English.")
    }

    @Test func `a refused choice says why and keeps the value`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/me/preferences") ? FakeMonica.refusal("locale", "The selected locale is invalid.") : nil
        }

        await viewModel.choose(.locale("de_DE"))

        #expect(viewModel.state.failure == .init(section: .formats, failure: .refused("The selected locale is invalid.")))
        #expect(viewModel.state.preferences?.locale == nil)
        #expect(viewModel.state.notice == nil)

        viewModel.dismissFailure()
        #expect(viewModel.state.failure == nil)
    }

    @Test func `a choice that cannot reach the instance says so`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.unreachable = true

        await viewModel.choose(.timeFormat(.twelve))

        #expect(viewModel.state.failure == .init(section: .formats, failure: .offline))
        #expect(viewModel.state.preferences?.timeFormat == .twentyFour)
    }

    @Test func `a 404 on a choice means an older instance`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/me/preferences") ? .json(404, #"{"message":"Not found."}"#) : nil
        }

        await viewModel.choose(.timeFormat(.twelve))

        #expect(viewModel.state.listsMissing)
        #expect(viewModel.state.failure == nil)
    }

    @Test func `on an older instance no choice opens nor is sent`() async throws {
        let viewModel = try await loadedViewModel(hasPreferencesAPI: false)

        viewModel.openSheet(.language)
        await viewModel.choose(.timeFormat(.twelve))

        #expect(viewModel.state.sheet == nil)
        #expect(!harness.monica.requests.contains { $0.url.path().hasSuffix("/me/preferences") })
    }

    // MARK: The time zone

    @Test func `a zone found by the search is saved`() async throws {
        let viewModel = try await loadedViewModel()

        viewModel.change(query: "lis")
        let lisbon = try #require(viewModel.state.results.first)
        await viewModel.pick(lisbon)

        #expect(person.timezone == "Europe/Lisbon")
        #expect(viewModel.state.preferences?.timezone == "Europe/Lisbon")
        #expect(viewModel.state.notice == .timezoneSaved)
        #expect(viewModel.state.query.isEmpty)
        #expect(viewModel.state.place == "Lisbon, Portugal")
        #expect(viewModel.state.preferences?.zone == lisbon)
    }

    @Test func `the device's zone is saved`() async throws {
        let viewModel = try await loadedViewModel(deviceTimeZone: "Asia/Tokyo")

        await viewModel.useDevice()

        #expect(person.timezone == "Asia/Tokyo")
        #expect(viewModel.state.notice == .timezoneSaved)
        #expect(viewModel.state.place == "Tokyo, Japan")
    }

    @Test func `a device zone the instance refuses says why`() async throws {
        let viewModel = try await loadedViewModel(deviceTimeZone: "Mars/Olympus")

        await viewModel.useDevice()

        #expect(viewModel.state.failure == .init(
            section: .timezone,
            failure: .refused("That is not a time zone the application knows. Search for the nearest city instead.")
        ))
        #expect(viewModel.state.preferences?.timezone == "Europe/Paris")
    }

    @Test func `an older instance takes the device's zone, but has no search`() async throws {
        let viewModel = try await loadedViewModel(hasPreferencesAPI: false, deviceTimeZone: "America/New_York")
        let lisbon = TimeZoneEntry(timezone: "Europe/Lisbon", city: "Lisbon", country: "Portugal")

        await viewModel.pick(lisbon)
        #expect(person.timezone == "Europe/Paris")

        await viewModel.useDevice()
        #expect(person.timezone == "America/New_York")
        #expect(viewModel.state.notice == .timezoneSaved)
        #expect(viewModel.state.place == nil)
    }

    @Test func `the help opens and closes`() async throws {
        let viewModel = try await loadedViewModel()

        viewModel.openHelp(.timezone)
        #expect(viewModel.state.help == .timezone)

        viewModel.closeHelp()
        #expect(viewModel.state.help == nil)
    }

    // MARK: The list of vaults

    @Test func `the list of vaults is skipped, then shown again`() async throws {
        let viewModel = try await loadedViewModel()

        await viewModel.setVaultList(false)
        #expect(!person.showsVaultList)
        #expect(viewModel.state.preferences?.showsVaultList == false)
        #expect(viewModel.state.notice == .vaultListHidden)

        await viewModel.setVaultList(true)
        #expect(person.showsVaultList)
        #expect(viewModel.state.notice == .vaultListShown)
    }

    @Test func `a refused switch goes back`() async throws {
        let viewModel = try await loadedViewModel()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/me/vault-list") ? FakeMonica.refusal("shows_vault_list", "Refused.") : nil
        }

        await viewModel.setVaultList(false)

        #expect(viewModel.state.preferences?.showsVaultList == true)
        #expect(viewModel.state.failure == .init(section: .vaultList, failure: .refused("Refused.")))
    }

    @Test func `an older instance still switches the list of vaults`() async throws {
        let viewModel = try await loadedViewModel(hasPreferencesAPI: false)

        await viewModel.setVaultList(false)

        #expect(!person.showsVaultList)
        #expect(viewModel.state.notice == .vaultListHidden)
    }
}
