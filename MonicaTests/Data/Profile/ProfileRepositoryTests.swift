// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

@MainActor
struct ProfileRepositoryTests {
    private let harness = Harness()

    private var repository: ProfileRepository {
        harness.profileRepository
    }

    private func signedIn() async throws {
        try await harness.signIn()
    }

    // MARK: Reading

    @Test func `nothing is kept before the instance answers`() async throws {
        try await signedIn()

        #expect(repository.cached() == nil)
    }

    @Test func `the profile the instance gives is kept, with when it was read`() async throws {
        try await signedIn()

        let profile = try await repository.profile()

        #expect(profile.name == "Michael Scott")
        #expect(repository.cached() == Cached(value: profile, updatedAt: harness.clock.now))
    }

    @Test func `a later answer replaces the copy and the session's name`() async throws {
        try await signedIn()
        _ = try await repository.profile()
        harness.monica.settings.person.firstName = "Pam"
        harness.clock.advance(by: 60)

        _ = try await repository.profile()

        #expect(repository.cached()?.value.firstName == "Pam")
        #expect(repository.cached()?.updatedAt == harness.clock.now)
        #expect(harness.sessionManager.session?.name == "Pam Scott")
    }

    @Test func `offline, the profile cannot be read and the copy stays`() async throws {
        try await signedIn()
        let profile = try await repository.profile()
        harness.monica.settings.unreachable = true

        await #expect(throws: ApiError.failed(.unreachable)) { try await repository.profile() }

        #expect(repository.cached()?.value == profile)
    }

    @Test func `the copy is erased with the session`() async throws {
        try await signedIn()
        _ = try await repository.profile()

        await harness.sessionManager.logOut()

        #expect(repository.cached() == nil)
    }

    // MARK: The photo

    @Test func `the photo is fetched once and kept`() async throws {
        harness.monica.settings.person.photo = Data([1, 2, 3])
        try await signedIn()
        _ = try await repository.profile()

        #expect(await repository.photo(.small) == Data([1, 2, 3]))
        #expect(await repository.photo(.small) == Data([1, 2, 3]))

        #expect(harness.monica.requests.count { $0.url.path().hasSuffix("/api/v1/me/photo/96") } == 1)
    }

    @Test func `without a photo nothing is asked`() async throws {
        try await signedIn()
        _ = try await repository.profile()

        #expect(await repository.photo(.large) == nil)
        #expect(!harness.monica.requests.contains { $0.url.path().contains("/me/photo") })
    }

    @Test func `another session never sees the photo of the one before`() async throws {
        harness.monica.settings.person.photo = Data([1])
        try await signedIn()
        _ = try await repository.profile()
        _ = await repository.photo(.small)
        await harness.sessionManager.logOut()
        harness.monica.settings.person.photo = Data([2])
        try await signedIn()
        _ = try await repository.profile()

        #expect(await repository.photo(.small) == Data([2]))
    }

    // MARK: The names

    @Test func `saving the names changes them on the instance and in the copy`() async throws {
        try await signedIn()

        let profile = try await repository.saveName(firstName: "Prison", lastName: "Mike")

        #expect(profile.name == "Prison Mike")
        #expect(harness.monica.settings.person.firstName == "Prison")
        #expect(repository.cached()?.value == profile)
        #expect(harness.sessionManager.session?.name == "Prison Mike")
    }

    @Test func `a refused name says why, under the field`() async throws {
        try await signedIn()

        await #expect(throws: ApiError.invalid(Refusal(
            message: "The first name field is required.", fields: ["first_name": "The first name field is required."]
        ))) { try await repository.saveName(firstName: "", lastName: "Scott") }
    }

    // MARK: The photo, changed

    @Test func `a new photo is sent as a file and shown at once`() async throws {
        try await signedIn()
        _ = try await repository.profile()

        let profile = try await repository.uploadPhoto(Data([9, 9]))

        #expect(profile.hasPhoto)
        #expect(harness.monica.settings.person.photo == Data([9, 9]))
        #expect(await repository.photo(.small) == Data([9, 9]))
    }

    @Test func `a replaced photo is fetched again`() async throws {
        harness.monica.settings.person.photo = Data([1])
        try await signedIn()
        _ = try await repository.profile()
        _ = await repository.photo(.small)

        _ = try await repository.uploadPhoto(Data([2]))

        #expect(await repository.photo(.small) == Data([2]))
    }

    @Test func `without uploads a photo is refused as not found`() async throws {
        harness.monica.settings.person.uploadsAvailable = false
        try await signedIn()

        await #expect(throws: ApiError.notFound) { try await repository.uploadPhoto(Data([1])) }
    }

    @Test func `removing the photo brings the initials back`() async throws {
        harness.monica.settings.person.photo = Data([1])
        try await signedIn()
        _ = try await repository.profile()
        _ = await repository.photo(.small)

        let profile = try await repository.removePhoto()

        #expect(!profile.hasPhoto)
        #expect(await repository.photo(.small) == nil)
    }

    // MARK: The address

    @Test func `the address changes with the right password, and is not confirmed yet`() async throws {
        try await signedIn()

        let profile = try await repository.changeEmail("prison.mike@dundermifflin.com", password: "secret")

        #expect(profile.email == "prison.mike@dundermifflin.com")
        #expect(!profile.emailVerified)
        #expect(harness.sessionManager.session?.email == "prison.mike@dundermifflin.com")
        let sent = try #require(harness.monica.requests.last { $0.url.path().hasSuffix("/me/email") })
        #expect(String(bytes: sent.body, encoding: .utf8) == #"{"email":"prison.mike@dundermifflin.com","password":"secret"}"#)
    }

    @Test func `a wrong password changes nothing`() async throws {
        try await signedIn()

        await #expect(throws: ApiError.invalid(Refusal(
            message: "That is not the right password.", fields: ["password": "That is not the right password."]
        ))) { try await repository.changeEmail("new@example.com", password: "wrong") }

        #expect(harness.monica.settings.person.email == "michael.scott@dundermifflin.com")
    }

    @Test func `an address taken by somebody else is refused under the address`() async throws {
        try await signedIn()

        await #expect(throws: ApiError.invalid(Refusal(
            message: "The email has already been taken.", fields: ["email": "The email has already been taken."]
        ))) { try await repository.changeEmail("dwight.schrute@dundermifflin.com", password: "secret") }
    }

    @Test func `too many attempts say so`() async throws {
        try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/me/email") ? .json(429, #"{"message":"Too Many Attempts."}"#) : nil
        }

        await #expect(throws: ApiError.failed(.tooManyAttempts)) {
            try await repository.changeEmail("new@example.com", password: "secret")
        }
    }

    // MARK: Deleting the account

    @Test func `deleting the account ends the session and erases the copy`() async throws {
        try await signedIn()
        _ = try await repository.profile()

        try await repository.deleteAccount(password: "secret")

        #expect(harness.monica.settings.person.isDeleted)
        #expect(harness.sessionManager.state == .signedOut(.accountDeleted))
        #expect(repository.cached() == nil)
        #expect(!harness.monica.requests.contains { $0.url.path().hasSuffix("/oauth/revoke") })
    }

    @Test func `a wrong password deletes nothing`() async throws {
        try await signedIn()

        await #expect(throws: ApiError.invalid(Refusal(
            message: "That is not the right password.", fields: ["password": "That is not the right password."]
        ))) { try await repository.deleteAccount(password: "wrong") }

        #expect(harness.sessionManager.session != nil)
        #expect(!harness.monica.settings.person.isDeleted)
    }

    @Test func `when the instance cannot delete now, nothing changes`() async throws {
        try await signedIn()
        let message = "Stripe could not be reached. Nothing was deleted."
        harness.monica.settings.override = { request in
            request.method == "DELETE" && request.url.path().hasSuffix("/api/v1/me") ? FakeMonica.refusal("account", message) : nil
        }

        await #expect(throws: ApiError.invalid(Refusal(message: message, fields: ["account": message]))) {
            try await repository.deleteAccount(password: "secret")
        }

        #expect(harness.sessionManager.session != nil)
    }

    @Test func `offline, the account is not deleted`() async throws {
        try await signedIn()
        harness.monica.settings.unreachable = true

        await #expect(throws: ApiError.failed(.unreachable)) { try await repository.deleteAccount(password: "secret") }

        #expect(harness.sessionManager.session != nil)
    }

    // MARK: The photo, offline

    @Test func `the photo the phone holds is read without asking the instance`() async throws {
        harness.monica.settings.person.photo = Data([1, 2, 3])
        try await signedIn()
        _ = try await repository.profile()
        #expect(repository.cachedPhoto(.small) == nil)

        _ = await repository.photo(.small)
        harness.monica.settings.unreachable = true

        #expect(repository.cachedPhoto(.small) == Data([1, 2, 3]))
        #expect(await repository.photo(.small) == Data([1, 2, 3]))
        #expect(repository.cachedPhoto(.large) == nil)
    }

    @Test func `a removed photo is gone from the copy`() async throws {
        harness.monica.settings.person.photo = Data([1])
        try await signedIn()
        _ = try await repository.profile()
        _ = await repository.photo(.small)

        _ = try await repository.removePhoto()

        #expect(repository.cachedPhoto(.small) == nil)
        #expect((try? harness.offlineCopy.context?.fetchCount(FetchDescriptor<CachedPhoto>())) == 0)
    }
}
