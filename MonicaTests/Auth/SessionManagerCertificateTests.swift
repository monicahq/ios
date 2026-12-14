// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct SessionManagerCertificateTests {
    @Test(arguments: [URLError.Code.clientCertificateRequired, .clientCertificateRejected])
    func `a certificate refusal when renewing keeps the session`(code: URLError.Code) async throws {
        let harness = Harness()
        try await harness.signIn()
        harness.monica.settings.override = { _ in .failure(code) }
        harness.clock.advance(by: 3600)

        await #expect(throws: AuthError.self) { _ = try await harness.sessionManager.authorizedGet("/api/v1/me") }

        #expect(harness.sessionManager.session != nil)
        #expect(harness.store.contains(.session))
    }

    @Test func `a certificate that cannot be read is said, with the session kept`() async throws {
        let harness = Harness()
        try await harness.signIn()
        try harness.certificates.save(
            harness.certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: harness.monica.base
        )
        harness.certificates.isUnavailable = true
        harness.monica.settings.override = { _ in .failure(.clientCertificateRequired) }
        harness.clock.advance(by: 3600)

        await #expect(throws: AuthError.certificateUnavailable) { _ = try await harness.sessionManager.authorizedGet("/api/v1/me") }

        #expect(harness.sessionManager.session != nil)
    }

    @Test func `a certificate refusal when signing out keeps the logout to tell the instance later`() async throws {
        let harness = Harness()
        try await harness.signIn()
        harness.monica.settings.override = { _ in .failure(.clientCertificateRequired) }

        await harness.sessionManager.logOut()

        #expect(harness.sessionManager.session == nil)
        #expect(harness.store.contains(.pendingRevocation))
    }
}
