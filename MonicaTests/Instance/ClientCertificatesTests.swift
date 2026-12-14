// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Security
import Testing

/// Runs against the simulator's real Keychain, each test with a label of its own.
struct ClientCertificatesTests {
    private let store = FakeSecretStore()
    private let label = "com.monicahq.ios.tests.\(UUID().uuidString)"
    private var certificates: KeychainClientCertificates {
        KeychainClientCertificates(store: store, label: label)
    }

    @Test func `opens a certificate file and names it`() throws {
        let pending = try certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase)

        #expect(pending.name == TestCertificate.aName)
        certificates.erase()
    }

    @Test func `opening a file adds nothing to the Keychain`() throws {
        func count(_ itemClass: CFString) -> Int {
            var result: CFTypeRef?
            let status = SecItemCopyMatching(
                [kSecClass: itemClass, kSecMatchLimit: kSecMatchLimitAll, kSecReturnRef: true] as CFDictionary,
                &result
            )
            return status == errSecSuccess ? (result as? [Any])?.count ?? 0 : 0
        }
        let before = [count(kSecClassKey), count(kSecClassCertificate), count(kSecClassIdentity)]

        _ = try certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase)

        #expect([count(kSecClassKey), count(kSecClassCertificate), count(kSecClassIdentity)] == before)
    }

    @Test func `a wrong passphrase is said`() {
        #expect(throws: CertificateImportError.wrongPassphrase) {
            _ = try certificates.open(TestCertificate.a, passphrase: "nope")
        }
    }

    @Test(arguments: [Data(), Data("not a certificate".utf8)])
    func `a file that is not a certificate is said`(file: Data) {
        #expect(throws: CertificateImportError.notACertificate) {
            _ = try certificates.open(file, passphrase: TestCertificate.passphrase)
        }
    }

    @Test func `opening keeps nothing: the instance has no certificate until it is saved`() throws {
        _ = try certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase)

        #expect(certificates.name(for: "https://monica.example.com") == nil)
        guard case .none = certificates.credential(for: "https://monica.example.com") else {
            Issue.record("nothing should be presented")
            return
        }
        certificates.erase()
    }

    @Test func `a saved certificate is presented to its instance only`() throws {
        let certificates = certificates
        let pending = try certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase)

        try certificates.save(pending, for: "https://monica.example.com")

        #expect(certificates.name(for: "https://monica.example.com") == TestCertificate.aName)
        #expect(certificates.name(for: "https://other.example.com") == nil)
        guard case .ready = certificates.credential(for: "https://monica.example.com") else {
            Issue.record("the saved certificate should be ready")
            return
        }
        guard case .none = certificates.credential(for: "https://other.example.com") else {
            Issue.record("another instance must get nothing")
            return
        }
        certificates.erase()
    }

    @Test func `a second certificate replaces the first`() throws {
        let certificates = certificates
        try certificates.save(
            certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase),
            for: "https://monica.example.com"
        )

        try certificates.save(
            certificates.open(TestCertificate.b, passphrase: TestCertificate.passphrase),
            for: "https://monica.example.com"
        )

        #expect(certificates.name(for: "https://monica.example.com") == TestCertificate.bName)
        guard case .ready = certificates.credential(for: "https://monica.example.com") else {
            Issue.record("the new certificate should be ready")
            return
        }
        certificates.erase()
    }

    @Test func `erasing removes the record and the identity`() throws {
        let certificates = certificates
        try certificates.save(
            certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase),
            for: "https://monica.example.com"
        )

        certificates.erase()

        #expect(certificates.name(for: "https://monica.example.com") == nil)
        #expect(!store.contains(.clientCertificate))
        var result: CFTypeRef?
        let status = SecItemCopyMatching([
            kSecClass: kSecClassIdentity, kSecAttrLabel: label, kSecReturnRef: true,
        ] as CFDictionary, &result)
        #expect(status == errSecItemNotFound)
    }

    @Test func `a record whose identity was lost is unavailable, not silently absent`() throws {
        let certificates = certificates
        try certificates.save(
            certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase),
            for: "https://monica.example.com"
        )
        for itemClass in [kSecClassIdentity, kSecClassKey, kSecClassCertificate] {
            SecItemDelete([kSecClass: itemClass, kSecAttrLabel: label] as CFDictionary)
        }

        guard case .unavailable = certificates.credential(for: "https://monica.example.com") else {
            Issue.record("a lost identity should be unavailable")
            return
        }
        certificates.erase()
    }

    @Test func `survives a new instance of the store, as after a relaunch`() throws {
        let certificates = certificates
        try certificates.save(
            certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase),
            for: "https://monica.example.com"
        )

        let relaunched = KeychainClientCertificates(store: store, label: label)

        guard case .ready = relaunched.credential(for: "https://monica.example.com") else {
            Issue.record("the certificate should survive")
            return
        }
        relaunched.erase()
    }
}
