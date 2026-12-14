// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct InstanceCheckerCertificateTests {
    private let certificates = FakeClientCertificates()

    private func checker() -> InstanceChecker {
        InstanceChecker(configuration: FakeMonica.configuration, certificates: certificates, appVersion: "1.0.0", allowsHTTP: false)
    }

    private func pending(_ file: Data = TestCertificate.a) throws -> PendingCertificate {
        try certificates.open(file, passphrase: TestCertificate.passphrase)
    }

    /// A proxy that answers its own page instead of Monica's status.
    private func proxy(refusing status: Int, contentType: String = "text/html") -> FakeMonica {
        let monica = FakeMonica()
        monica.settings.override = { _ in .data(
            status,
            Data("<html>No required SSL certificate was sent</html>".utf8),
            contentType: contentType
        ) }
        return monica
    }

    @Test(arguments: [400, 403, 495, 496])
    func `a proxy page asking for a certificate is told when none is chosen`(status: Int) async {
        let monica = proxy(refusing: status)

        await #expect(throws: AuthError.certificateRequired) { _ = try await checker().check(draft: monica.host) }
    }

    @Test(arguments: [400, 403, 495, 496])
    func `a proxy page refusing the chosen certificate is told`(status: Int) async throws {
        let monica = proxy(refusing: status)

        await #expect(throws: AuthError.certificateRejected) {
            _ = try await checker().check(draft: monica.host, certificate: pending())
        }
    }

    @Test func `a saved certificate that cannot be read is told`() async throws {
        let monica = proxy(refusing: 400)
        try certificates.save(pending(), for: monica.base)
        certificates.isUnavailable = true

        await #expect(throws: AuthError.certificateUnavailable) { _ = try await checker().check(draft: monica.host) }
    }

    @Test func `a refusal that is Monica's own JSON keeps its meaning`() async {
        let monica = FakeMonica()
        monica.settings.override = { _ in .json(403, #"{"message":"Forbidden"}"#) }

        await #expect(throws: AuthError.notMonica) { _ = try await checker().check(draft: monica.host) }
    }

    @Test func `a transport refusal of the certificate is told`() async throws {
        let monica = FakeMonica()
        monica.settings.override = { _ in .failure(.clientCertificateRequired) }

        await #expect(throws: AuthError.certificateRequired) { _ = try await checker().check(draft: monica.host) }
    }

    @Test func `the check is made with the saved certificate of that address`() async throws {
        let monica = FakeMonica()
        try certificates.save(pending(), for: monica.base)
        monica.settings.override = { _ in nil }

        let description = try await checker().check(draft: monica.host)

        #expect(description.base == monica.base)
    }

    @Test func `a certificate saved for another address is never used`() async throws {
        let monica = FakeMonica()
        let other = FakeMonica()
        try certificates.save(pending(), for: other.base)

        guard case .none = certificates.credential(for: monica.base) else {
            Issue.record("another address must get nothing")
            return
        }
        _ = try await checker().check(draft: monica.host)
    }
}
