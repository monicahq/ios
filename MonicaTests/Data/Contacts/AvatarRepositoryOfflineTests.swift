// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import SwiftData
import Testing

/// Photos are kept in the offline copy (`specs/025-offline-photos`): shown again after a restart and
/// without a connection, trimmed per kind, and gone with the copy.
@MainActor
struct AvatarRepositoryOfflineTests {
    private let harness = Harness()
    private let photo = Data([0x52, 0x49, 0x46, 0x46])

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

    private var storedCount: Int {
        (try? harness.offlineCopy.context?.fetchCount(FetchDescriptor<CachedPhoto>())) ?? 0
    }

    /// The app after a relaunch: a new session manager on the same Keychain and copy folder, and a
    /// new repository with an empty memory.
    private func relaunchedRepository() -> AvatarRepository {
        let copy = harness.relaunchedCopy()
        let session = harness.relaunched(copy: copy)
        return AvatarRepository(sessionManager: session, offlineCopy: copy, now: { [clock = harness.clock] in clock.now })
    }

    @Test func `a photo seen shows again after a restart, with the instance out of reach`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())
        harness.clock.advance(by: 7200)
        harness.monica.settings.unreachable = true

        let relaunched = relaunchedRepository()

        #expect(try relaunched.cached(at: address()) == photo)
        #expect(try await relaunched.avatar(at: address()) == photo)
    }

    @Test func `a photo never seen is nothing offline`() async throws {
        try await signedIn(photos: 2)
        _ = try await harness.avatarRepository.avatar(at: address("p1"))
        harness.monica.settings.unreachable = true

        let relaunched = relaunchedRepository()

        #expect(try relaunched.cached(at: address("p2")) == nil)
        #expect(try await relaunched.avatar(at: address("p2")) == nil)
    }

    @Test func `a photo received less than an hour ago is not fetched again after a restart`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())
        harness.clock.advance(by: 3599)

        #expect(try await relaunchedRepository().avatar(at: address()) == photo)

        #expect(avatarRequests == 1)
    }

    @Test func `an older photo is fetched again, and the old one stays when that fails`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())
        harness.clock.advance(by: 3600)
        #expect(try await harness.avatarRepository.avatar(at: address()) == photo)
        #expect(avatarRequests == 2)

        harness.clock.advance(by: 3600)
        harness.monica.settings.unreachable = true
        #expect(try await harness.avatarRepository.avatar(at: address()) == photo)
    }

    @Test func `a photo the instance no longer has is dropped from the copy`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())
        #expect(storedCount == 1)
        harness.clock.advance(by: 3600)
        harness.monica.settings.override = { request in request.url.path().hasSuffix("/avatar") ? .json(404, "{}") : nil }

        #expect(try await harness.avatarRepository.avatar(at: address()) == nil)

        #expect(storedCount == 0)
        #expect(try harness.avatarRepository.cached(at: address()) == nil)
    }

    @Test func `an answer that is not a photo is not kept`() async throws {
        try await signedIn()
        harness.monica.settings.override = { request in request.url.path().hasSuffix("/avatar") ? .json(200, #"{"message":"no"}"#) : nil }

        #expect(try await harness.avatarRepository.avatar(at: address()) == nil)

        #expect(storedCount == 0)
    }

    @Test func `the copy keeps the latest two hundred faces`() async throws {
        try await signedIn(photos: 201)

        for contact in 1 ... 201 {
            _ = try await harness.avatarRepository.avatar(at: address("p\(contact)"))
            harness.clock.advance(by: 1)
        }

        #expect(storedCount == 200)
        let relaunched = relaunchedRepository()
        #expect(try relaunched.cached(at: address("p1")) == nil)
        #expect(try relaunched.cached(at: address("p2")) == photo)
    }

    @Test func `pictures are kept thirty at most and never push faces out`() async throws {
        try await signedIn(photos: 32)
        _ = try await harness.avatarRepository.avatar(at: address("p1"), kind: .face)
        harness.clock.advance(by: 1)

        for contact in 2 ... 32 {
            _ = try await harness.avatarRepository.avatar(at: address("p\(contact)"), kind: .picture)
            harness.clock.advance(by: 1)
        }

        #expect(storedCount == 31)
        let relaunched = relaunchedRepository()
        #expect(try relaunched.cached(at: address("p1")) == photo)
        #expect(try relaunched.cached(at: address("p2")) == nil)
        #expect(try relaunched.cached(at: address("p3")) == photo)
    }

    @Test func `several photos are read from the copy at once`() async throws {
        try await signedIn(photos: 2)
        _ = try await harness.avatarRepository.avatar(at: address("p1"))
        let known = try await relaunchedRepository().cached(at: [address("p1"), address("p2")])

        #expect(try known == [address("p1"): photo])
    }

    @Test func `no photo is left once the session ends`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())

        await harness.sessionManager.logOut()

        #expect(try harness.avatarRepository.cached(at: address()) == nil)
        try await harness.signIn()
        #expect(storedCount == 0)
        #expect(try harness.avatarRepository.cached(at: address()) == nil)
    }

    @Test func `forgetting a photo removes it from memory and the copy`() async throws {
        try await signedIn()
        _ = try await harness.avatarRepository.avatar(at: address())

        let target = try address()
        harness.avatarRepository.forget([target])

        #expect(storedCount == 0)
        #expect(try harness.avatarRepository.cached(at: address()) == nil)
    }
}
