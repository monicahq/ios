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
            updatedAt: Date(timeIntervalSince1970: 1_756_339_200)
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
}
