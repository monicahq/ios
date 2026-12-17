// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct AvatarRepositoryTests {
    private let harness = Harness()
    private let photo = Data([0x52, 0x49, 0x46, 0x46])
    private let repository: AvatarRepository

    init() {
        repository = AvatarRepository(
            sessionManager: harness.sessionManager, offlineCopy: harness.offlineCopy, now: { [clock = harness.clock] in clock.now }
        )
    }

    /// Signs in to an account whose one vault has `count` faces with a photo, `p1`, `p2`…
    private func signedIn(photos count: Int = 1) async throws {
        harness.monica.settings.vaults = [FakeMonica.Vault(
            id: "personal",
            name: "Personal",
            faces: (1 ... count).map { FakeMonica.Face(id: "p\($0)", name: "Person \($0)", photo: photo) }
        )]
        try await harness.signIn()
    }

    private func address(_ contact: String = "p1") throws -> URL {
        try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/\(contact)/avatar")
    }

    private var avatarRequests: Int {
        harness.monica.requests.count { $0.url.path().hasSuffix("/avatar") }
    }

    @Test func `returns the photo and keeps it for the hour`() async throws {
        try await signedIn()

        #expect(try await repository.avatar(at: address()) == photo)
        harness.clock.advance(by: 3599)
        #expect(try await repository.avatar(at: address()) == photo)

        #expect(avatarRequests == 1)
    }

    @Test func `after an hour, the photo is fetched again`() async throws {
        try await signedIn()

        _ = try await repository.avatar(at: address())
        harness.clock.advance(by: 3600)
        #expect(try await repository.avatar(at: address()) == photo)

        #expect(avatarRequests == 2)
    }

    @Test func `keeps two hundred photos at most, forgetting the oldest`() async throws {
        try await signedIn(photos: 201)

        for contact in 1 ... 201 {
            _ = try await repository.avatar(at: address("p\(contact)"))
            harness.clock.advance(by: 1)
        }
        _ = try await repository.avatar(at: address("p201"))
        _ = try await repository.avatar(at: address("p2"))
        #expect(avatarRequests == 201)

        _ = try await repository.avatar(at: address("p1"))
        #expect(avatarRequests == 202)
    }

    @Test func `a missing photo is nothing, and asked again next time`() async throws {
        try await signedIn()

        #expect(try await repository.avatar(at: address("nobody")) == nil)
        #expect(try await repository.avatar(at: address("nobody")) == nil)

        #expect(avatarRequests == 2)
    }

    @Test(arguments: [
        FakeMonica.Answer.failure(.notConnectedToInternet),
        .json(200, #"{"message":"not a photo"}"#),
        .json(403, #"{"message":"Forbidden."}"#),
        .json(500, "<html>Oops</html>"),
    ])
    func `an answer that is not a photo is nothing, and not kept`(answer: FakeMonica.Answer) async throws {
        try await signedIn()
        harness.monica.settings.override = { request in request.url.path().hasSuffix("/avatar") ? answer : nil }

        #expect(try await repository.avatar(at: address()) == nil)
        harness.monica.settings.override = nil
        #expect(try await repository.avatar(at: address()) == photo)
    }

    @Test func `an address that is not the instance's is nothing, without asking`() async throws {
        try await signedIn()

        #expect(try await repository.avatar(at: url("https://elsewhere.test/api/v1/vaults/personal/contacts/p1/avatar")) == nil)
        #expect(avatarRequests == 0)
    }

    @Test func `another session does not see the photos of the one before`() async throws {
        try await signedIn()
        _ = try await repository.avatar(at: address())

        await harness.sessionManager.logOut()
        #expect(try await repository.avatar(at: address()) == nil)
        try await harness.signIn()
        #expect(try await repository.avatar(at: address()) == photo)

        #expect(avatarRequests == 2)
    }
}
