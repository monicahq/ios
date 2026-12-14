// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct MonicaClientCertificateTests {
    private let monica = FakeMonica()

    private func credential() throws -> CertificateCredential {
        let pending = try KeychainClientCertificates(store: FakeSecretStore(), label: "com.monicahq.ios.tests.\(UUID().uuidString)")
            .open(TestCertificate.a, passphrase: TestCertificate.passphrase)
        return .ready(pending.credential)
    }

    private func space(
        host: String, port: Int = 443, proto: String = "https", method: String = NSURLAuthenticationMethodClientCertificate
    ) -> URLProtectionSpace {
        URLProtectionSpace(host: host, port: port, protocol: proto, realm: nil, authenticationMethod: method)
    }

    private func answer(_ space: URLProtectionSpace, base: String, _ credential: CertificateCredential) -> URLSession
        .AuthChallengeDisposition
    {
        clientCertificateAnswer(to: space, base: base, credential: credential).0
    }

    @Test func `presents the certificate to the instance's own origin`() throws {
        let answer = try clientCertificateAnswer(
            to: space(host: "monica.example.com"), base: "https://monica.example.com", credential: credential()
        )

        #expect(answer.0 == .useCredential)
        #expect(answer.1 != nil)
    }

    @Test func `the default port is the same origin as the explicit one`() throws {
        let credential = try credential()

        #expect(answer(space(host: "Monica.Example.com"), base: "https://monica.example.com:443/monica", credential) == .useCredential)
        #expect(answer(space(host: "monica.example.com", port: 8443), base: "https://monica.example.com:8443", credential) ==
            .useCredential)
    }

    @Test func `never presents it to another host, port or scheme`() throws {
        let credential = try credential()
        let base = "https://monica.example.com"

        #expect(answer(space(host: "evil.example.com"), base: base, credential) == .performDefaultHandling)
        #expect(answer(space(host: "monica.example.com.evil.com"), base: base, credential) == .performDefaultHandling)
        #expect(answer(space(host: "monica.example.com", port: 8443), base: base, credential) == .performDefaultHandling)
        #expect(answer(space(host: "monica.example.com", port: 80, proto: "http"), base: base, credential) == .performDefaultHandling)
    }

    @Test func `leaves every other challenge, such as the server's own certificate, to the system`() throws {
        let trust = space(host: "monica.example.com", method: NSURLAuthenticationMethodServerTrust)

        #expect(try answer(trust, base: "https://monica.example.com", credential()) == .performDefaultHandling)
    }

    @Test func `presents nothing when there is nothing to present`() {
        let challenge = space(host: "monica.example.com")

        #expect(answer(challenge, base: "https://monica.example.com", .none) == .performDefaultHandling)
        #expect(answer(challenge, base: "https://monica.example.com", .unavailable) == .performDefaultHandling)
    }

    @Test func `a refused certificate is reported as such`() async throws {
        monica.settings.override = { _ in .failure(.clientCertificateRejected) }
        let client = MonicaClient(base: monica.base, configuration: FakeMonica.configuration)

        await #expect(throws: AuthError.certificateRejected) { _ = try await client.get(url("\(monica.base)/api/v1/status")) }
    }

    @Test func `a certificate that is saved but unreadable is reported as unavailable`() async throws {
        let certificates = FakeClientCertificates()
        try certificates.save(certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: monica.base)
        certificates.isUnavailable = true
        monica.settings.override = { _ in .failure(.clientCertificateRequired) }
        let client = MonicaClient(base: monica.base, configuration: FakeMonica.configuration, certificates: certificates)

        await #expect(throws: AuthError.certificateUnavailable) { _ = try await client.get(url("\(monica.base)/api/v1/status")) }
    }

    @Test func `a readable certificate that is refused stays a refusal`() async throws {
        let certificates = FakeClientCertificates()
        try certificates.save(certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: monica.base)
        monica.settings.override = { _ in .failure(.clientCertificateRejected) }
        let client = MonicaClient(base: monica.base, configuration: FakeMonica.configuration, certificates: certificates)

        await #expect(throws: AuthError.certificateRejected) { _ = try await client.get(url("\(monica.base)/api/v1/status")) }
    }
}
