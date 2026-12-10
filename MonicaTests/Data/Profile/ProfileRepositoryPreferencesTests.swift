// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct ProfileRepositoryPreferencesTests {
    private let harness = Harness()

    private var repository: ProfileRepository {
        harness.profileRepository
    }

    private func signedIn(hasPreferencesAPI: Bool = true) async throws {
        harness.monica.settings.person.hasPreferencesAPI = hasPreferencesAPI
        try await harness.signIn()
        _ = try await repository.profile()
    }

    private var kept: AccountPreferences? {
        repository.cached()?.value.preferences
    }

    private func sentBody(_ suffix: String) -> NSDictionary? {
        harness.monica.requests.last { $0.url.path().hasSuffix(suffix) }
            .flatMap { try? JSONSerialization.jsonObject(with: $0.body) as? NSDictionary }
    }

    // MARK: Reading

    @Test func `the preferences are kept with the profile`() async throws {
        try await signedIn()

        #expect(kept?.timezone == "Europe/Paris")
        #expect(kept?.isAvailable == true)
    }

    @Test func `reads the languages and the time zones the instance offers`() async throws {
        try await signedIn()

        let languages = try await repository.languages()
        let zones = try await repository.timezones()

        #expect(languages.map(\.code) == ["de_DE", "en", "fr_FR"])
        #expect(zones.count == FakeMonica.timezones.count)
        #expect(zones.first { $0.timezone == "Antarctica/Troll" }?.name == "Troll")
    }

    @Test func `an older instance has no lists`() async throws {
        try await signedIn(hasPreferencesAPI: false)

        await #expect(throws: ApiError.notFound) { try await repository.languages() }
        await #expect(throws: ApiError.notFound) { try await repository.timezones() }
    }

    @Test func `the descriptions of the language and the zone are kept for reading offline`() async throws {
        try await signedIn()
        let english = try #require(try await repository.languages().first { $0.code == "en" })
        let paris = try #require(try await repository.timezones().first { $0.timezone == "Europe/Paris" })
        let readAt = try #require(repository.cached()?.updatedAt)
        harness.clock.advance(by: 60)

        let remembered = repository.remember(language: english, zone: paris)

        #expect(remembered?.language == english)
        #expect(kept?.zone == paris)
        // Remembering is not hearing from the instance: the copy's date stays.
        #expect(repository.cached()?.updatedAt == readAt)
    }

    @Test func `the descriptions stay while the language and the zone stay`() async throws {
        try await signedIn()
        let english = try #require(try await repository.languages().first { $0.code == "en" })
        let paris = try #require(try await repository.timezones().first { $0.timezone == "Europe/Paris" })
        repository.remember(language: english, zone: paris)

        _ = try await repository.savePreferences(.timeFormat(.twelve))

        #expect(kept?.language == english)
        #expect(kept?.zone == paris)
    }

    @Test func `a new language or zone drops the old description`() async throws {
        try await signedIn()
        let english = try #require(try await repository.languages().first { $0.code == "en" })
        let paris = try #require(try await repository.timezones().first { $0.timezone == "Europe/Paris" })
        repository.remember(language: english, zone: paris)

        _ = try await repository.savePreferences(.locale("fr_FR"))
        _ = try await repository.saveTimezone("Europe/Lisbon")

        #expect(kept?.language == nil)
        #expect(kept?.zone == nil)
    }

    // MARK: Changing

    @Test func `a choice is saved and kept`() async throws {
        try await signedIn()

        let profile = try await repository.savePreferences(.dateFormat(.yearFirst))

        #expect(profile.preferences?.dateFormat == .yearFirst)
        #expect(kept?.dateFormat == .yearFirst)
        #expect(sentBody("/api/v1/me/preferences") == ["date_format": "Y-m-d"])
        #expect(harness.monica.requests.last?.method == "PUT")
    }

    @Test func `a format can follow the language again`() async throws {
        harness.monica.settings.person.numberFormat = "dot_comma"
        try await signedIn()

        let profile = try await repository.savePreferences(.numberFormat(nil))

        #expect(profile.preferences?.numberFormat == nil)
        #expect(harness.monica.settings.person.numberFormat == nil)
    }

    @Test func `a refused choice changes nothing kept`() async throws {
        try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/me/preferences") ? FakeMonica.refusal("locale", "The selected locale is invalid.") : nil
        }

        await #expect(throws: ApiError.self) { try await repository.savePreferences(.locale("xx")) }

        #expect(kept?.locale == nil)
    }

    @Test func `an older instance cannot save a choice`() async throws {
        try await signedIn(hasPreferencesAPI: false)

        await #expect(throws: ApiError.notFound) { try await repository.savePreferences(.timeFormat(.twelve)) }
    }

    @Test func `the time zone is saved and kept, on an older instance too`() async throws {
        try await signedIn(hasPreferencesAPI: false)

        let profile = try await repository.saveTimezone("America/New_York")

        #expect(profile.preferences?.timezone == "America/New_York")
        #expect(kept?.timezone == "America/New_York")
        #expect(sentBody("/api/v1/me/timezone") == ["timezone": "America/New_York"])
    }

    @Test func `a zone the instance does not know is refused under it`() async throws {
        try await signedIn()

        await #expect {
            try await repository.saveTimezone("Mars/Olympus")
        } throws: { error in
            guard case let ApiError.invalid(refusal) = error else { return false }
            return refusal.fields["timezone"] != nil
        }
        #expect(kept?.timezone == "Europe/Paris")
    }

    @Test func `the list of vaults is shown or skipped`() async throws {
        try await signedIn()

        let hidden = try await repository.saveVaultList(shown: false)

        #expect(hidden.preferences?.showsVaultList == false)
        #expect(kept?.showsVaultList == false)
        #expect(sentBody("/api/v1/me/vault-list") == ["shows_vault_list": false])

        let shown = try await repository.saveVaultList(shown: true)

        #expect(shown.preferences?.showsVaultList == true)
    }
}
