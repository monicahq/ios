// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ProfileTests {
    private func decoded(_ json: String) throws -> Profile {
        try JSONDecoder().decode(ProfileDocument.self, from: Data(json.utf8)).profile
    }

    @Test func `reads everything the profile page needs`() throws {
        let profile = try decoded(FakeMonica.meJSON(FakeMonica.Person(photo: Data([1])), base: "https://monica.test"))

        #expect(profile == Profile(
            firstName: "Michael", lastName: "Scott", email: "michael.scott@dundermifflin.com", emailVerified: true,
            nameOrder: "given_first", hasPhoto: true, hasPassword: true, uploadsAvailable: true, hasSubscription: false,
            photoAddress: URL(string: "https://monica.test/api/v1/me/photo/96"),
            updatedAt: Date(timeIntervalSince1970: 1_756_339_200),
            preferences: AccountPreferences(
                locale: nil, timeFormat: .twentyFour, dateFormat: nil, numberFormat: nil, usesReadableAddresses: true,
                showsVaultList: true, timezone: "Europe/Paris"
            )
        ))
        #expect(profile.name == "Michael Scott")
        #expect(profile.initials == "MS")
    }

    @Test func `without a photo there is no address to read it from`() throws {
        let profile = try decoded(FakeMonica.meJSON(FakeMonica.Person(), base: "https://monica.test"))

        #expect(!profile.hasPhoto)
        #expect(profile.photoAddress == nil)
    }

    @Test func `the name follows the order the person chose`() throws {
        let profile = try decoded(FakeMonica.meJSON(FakeMonica.Person(nameOrder: "family_first"), base: "https://monica.test"))

        #expect(profile.name == "Scott Michael")
    }

    @Test func `an instance that does not say what it offers offers nothing`() throws {
        let profile = try decoded(#"{"data":{"attributes":{"first_name":"Pam","last_name":"Beesly","email":"pam@example.com"}}}"#)

        #expect(profile.emailVerified)
        #expect(!profile.hasPhoto && !profile.hasPassword && !profile.uploadsAvailable && !profile.hasSubscription)
        #expect(profile.updatedAt == nil)
    }

    @Test func `a passkey-only account has no password`() throws {
        let profile = try decoded(FakeMonica.meJSON(FakeMonica.Person(password: nil), base: "https://monica.test"))

        #expect(!profile.hasPassword)
    }

    // MARK: The preferences

    @Test func `reads the preferences the instance sends`() throws {
        var person = FakeMonica.Person()
        person.locale = "fr_FR"
        person.timeFormat = "12"
        person.dateFormat = "Y-m-d"
        person.numberFormat = "space_comma"
        person.usesReadableAddresses = false
        person.showsVaultList = false
        person.timezone = "Europe/Lisbon"

        let preferences = try #require(decoded(FakeMonica.meJSON(person, base: "https://monica.test")).preferences)

        #expect(preferences == AccountPreferences(
            locale: "fr_FR", timeFormat: .twelve, dateFormat: .yearFirst, numberFormat: .spaceComma, usesReadableAddresses: false,
            showsVaultList: false, timezone: "Europe/Lisbon"
        ))
        #expect(preferences.isAvailable)
    }

    @Test func `an instance older than the preferences API cannot change them`() throws {
        let preferences = try #require(
            decoded(FakeMonica.meJSON(FakeMonica.Person(hasPreferencesAPI: false), base: "https://monica.test")).preferences
        )

        #expect(preferences.usesReadableAddresses == nil)
        #expect(!preferences.isAvailable)
    }

    @Test func `what an instance does not say reads as the web's defaults`() throws {
        let preferences = try #require(
            decoded(#"{"data":{"attributes":{"first_name":"Pam","last_name":"Beesly","email":"pam@example.com","time_format":"6"}}}"#)
                .preferences
        )

        #expect(preferences.timeFormat == .twentyFour)
        #expect(preferences.dateFormat == nil && preferences.numberFormat == nil)
        #expect(preferences.showsVaultList)
        #expect(preferences.timezone == "UTC")
    }

    @Test func `a profile kept before the preferences still opens, without them`() throws {
        var profile = try decoded(FakeMonica.meJSON(FakeMonica.Person(), base: "https://monica.test"))
        profile.preferences = nil
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(profile)) as? [String: Any])
        json.removeValue(forKey: "preferences")

        let kept = try JSONDecoder().decode(Profile.self, from: JSONSerialization.data(withJSONObject: json))

        #expect(kept == profile)
        #expect(kept.preferences == nil)
    }
}
