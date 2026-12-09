// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// `SessionManager.authorizedImage(at:)`: a photo the instance serves only to the session's token.
@MainActor
struct SessionManagerImageTests {
    private let harness = Harness()
    private let photo = Data([0x52, 0x49, 0x46, 0x46])

    private var address: URL {
        get throws { try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/pam/avatar") }
    }

    private func signedIn() async throws {
        harness.monica.settings.vaults = [FakeMonica.Vault(
            id: "personal",
            name: "Personal",
            faces: [FakeMonica.Face(id: "pam", name: "Pam Beesly", photo: photo)]
        )]
        try await harness.signIn()
    }

    private var avatarRequests: [FakeMonica.Request] {
        harness.monica.requests.filter { $0.url.path().hasSuffix("/avatar") }
    }

    @Test func `fetches the photo with the session's token, asking for an image`() async throws {
        try await signedIn()

        let response = try await harness.sessionManager.authorizedImage(at: address)

        #expect(response.status == 200)
        #expect(response.data == photo)
        #expect(response.contentType == "image/webp")
        let request = try #require(avatarRequests.first)
        #expect(request.headers["Authorization"] == "Bearer \(harness.sessionManager.session?.accessToken ?? "")")
        #expect(request.headers["Accept"] == "image/*")
    }

    @Test(arguments: [
        "https://elsewhere.test/api/v1/vaults/personal/contacts/pam/avatar",
        "http://HOST/api/v1/vaults/personal/contacts/pam/avatar",
    ])
    func `an address that is not the instance's is refused without asking`(address: String) async throws {
        try await signedIn()
        let foreign = try url(address.replacingOccurrences(of: "HOST", with: harness.monica.host))
        let before = harness.monica.requests.count

        await #expect(throws: AuthError.unexpectedAnswer) { _ = try await harness.sessionManager.authorizedImage(at: foreign) }
        #expect(harness.monica.requests.count == before)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `an address outside the instance's path is refused without asking`() async throws {
        let monica = FakeMonica(path: "/monica")
        let harness = Harness(monica: monica)
        try await harness.signIn()
        let before = monica.requests.count

        let outside = try url("https://\(monica.host)/other/api/v1/vaults/personal/contacts/pam/avatar")
        await #expect(throws: AuthError.unexpectedAnswer) { _ = try await harness.sessionManager.authorizedImage(at: outside) }
        let lookalike = try url("https://\(monica.host)/monica-other/api/v1/vaults/personal/contacts/pam/avatar")
        await #expect(throws: AuthError.unexpectedAnswer) { _ = try await harness.sessionManager.authorizedImage(at: lookalike) }
        #expect(monica.requests.count == before)
    }

    @Test func `a photo that does not exist answers not found`() async throws {
        try await signedIn()

        let response = try await harness.sessionManager
            .authorizedImage(at: url("\(harness.monica.base)/api/v1/vaults/personal/contacts/nobody/avatar"))

        #expect(response.status == 404)
    }

    @Test func `an unauthenticated answer renews once and retries once`() async throws {
        try await signedIn()
        let original = try #require(harness.sessionManager.session?.accessToken)
        harness.monica.settings.override = { request in
            request.headers["Authorization"] == "Bearer \(original)" ? .json(401, #"{"message":"Unauthenticated."}"#) : nil
        }

        let response = try await harness.sessionManager.authorizedImage(at: address)

        #expect(response.data == photo)
        #expect(harness.monica.tokenRequestCount == 2)
        #expect(avatarRequests.count == 2)
    }

    @Test func `still unauthenticated after a renewal ends the session`() async throws {
        try await signedIn()
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/avatar") ? .json(401, #"{"message":"Unauthenticated."}"#) : nil
        }

        await #expect(throws: AuthError.sessionEnded) { _ = try await harness.sessionManager.authorizedImage(at: address) }
        #expect(harness.sessionManager.state == .signedOut(.ended))
    }

    @Test func `a photo arriving after a logout is thrown away`() async throws {
        try await signedIn()
        let photo = photo
        harness.monica.settings.override = { request in
            request.url.path().hasSuffix("/avatar") ? .delayed(0.5, .data(200, photo, contentType: "image/webp")) : nil
        }
        let sessionManager = harness.sessionManager
        let address = try address

        let request = Task { try await sessionManager.authorizedImage(at: address) }
        try await Task.sleep(for: .milliseconds(100))
        await sessionManager.logOut()

        await #expect(throws: AuthError.cancelled) { _ = try await request.value }
    }

    @Test func `nothing is asked when signed out`() async throws {
        await #expect(throws: AuthError.sessionEnded) { _ = try await harness.sessionManager.authorizedImage(at: address) }
        #expect(harness.monica.requests.isEmpty)
    }

    // MARK: Files

    @Test func `fetches a file with the session's token, accepting any type`() async throws {
        try await signedIn()

        let response = try await harness.sessionManager.authorizedFile(at: address)

        #expect(response.status == 200)
        let request = try #require(avatarRequests.first)
        #expect(request.headers["Accept"] == "*/*")
        #expect(request.headers["Authorization"]?.hasPrefix("Bearer ") == true)
    }

    @Test func `a file outside the instance is refused without asking`() async throws {
        try await signedIn()
        let before = harness.monica.requests.count

        let foreign = try url("https://elsewhere.test/api/v1/vaults/personal/contacts/pam/files/x/content")
        await #expect(throws: AuthError.unexpectedAnswer) { _ = try await harness.sessionManager.authorizedFile(at: foreign) }
        #expect(harness.monica.requests.count == before)
    }

    @Test func `no file is asked without a session`() async throws {
        await #expect(throws: AuthError.sessionEnded) { _ = try await harness.sessionManager.authorizedFile(at: address) }
    }
}
