// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Security

/// The client certificate in the Keychain, readable by this app only, on this device only, never
/// in a backup or on another iPhone, and readable once the phone was unlocked after starting, so
/// a renewal works in the background. The identity is the Keychain item; the address it belongs to
/// and its name are a record in the secret store.
struct KeychainClientCertificates: ClientCertificates {
    struct WriteError: Error {
        let status: OSStatus
    }

    private struct Record: Codable {
        var instance: String
        var name: String
    }

    let label: String
    private let store: any SecretStore

    init(store: any SecretStore, label: String = "com.monicahq.ios.client-certificate") {
        self.store = store
        self.label = label
    }

    func open(_ file: Data, passphrase: String) throws(CertificateImportError) -> PendingCertificate {
        var items: CFArray?
        let status = SecPKCS12Import(file as CFData, [kSecImportExportPassphrase as String: passphrase] as CFDictionary, &items)
        guard status == errSecSuccess else {
            throw status == errSecAuthFailed ? .wrongPassphrase : .notACertificate
        }
        guard let entries = items as NSArray?,
              let entry = entries.firstObject as? NSDictionary,
              let identity = Self.identity(entry[kSecImportItemIdentity as String])
        else { throw .notACertificate }
        var certificate: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess,
              let certificate,
              let name = SecCertificateCopySubjectSummary(certificate) as String?
        else { throw .notACertificate }
        // The chain starts with the identity's own certificate, which the credential already has.
        let chain = (entry[kSecImportItemCertChain as String] as? NSArray)?.compactMap { item in
            CFGetTypeID(item as CFTypeRef) == SecCertificateGetTypeID() ? unsafeBitCast(item as CFTypeRef, to: SecCertificate.self) : nil
        } ?? []
        return PendingCertificate(name: name, identity: identity, chain: Array(chain.dropFirst()))
    }

    func save(_ pending: PendingCertificate, for base: String) throws {
        removeIdentity()
        // No user presence is asked: a renewal runs in the background. The item is still readable
        // only after the first unlock, on this device, by this app.
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, [], nil
        ) else { throw WriteError(status: errSecParam) }
        let status = SecItemAdd([
            kSecValueRef: pending.identity,
            kSecAttrLabel: label,
            kSecAttrAccessControl: access,
        ] as CFDictionary, nil)
        guard status == errSecSuccess else { throw WriteError(status: status) }
        try store.write(Record(instance: base, name: pending.name), for: .clientCertificate)
    }

    func erase() {
        store.delete(.clientCertificate)
        removeIdentity()
    }

    func name(for base: String) -> String? {
        record(for: base)?.name
    }

    func credential(for base: String) -> CertificateCredential {
        guard record(for: base) != nil else { return .none }
        var result: CFTypeRef?
        let status = SecItemCopyMatching([
            kSecClass: kSecClassIdentity,
            kSecAttrLabel: label,
            kSecReturnRef: true,
            kSecMatchLimit: kSecMatchLimitOne,
        ] as CFDictionary, &result)
        guard status == errSecSuccess, let identity = Self.identity(result) else { return .unavailable }
        return .ready(URLCredential(identity: identity, certificates: nil, persistence: .none))
    }

    /// Core Foundation types cannot be checked with `as?`: the type id says what the value is.
    private static func identity(_ value: Any?) -> SecIdentity? {
        guard let value, CFGetTypeID(value as CFTypeRef) == SecIdentityGetTypeID() else { return nil }
        return unsafeBitCast(value as CFTypeRef, to: SecIdentity.self)
    }

    private func record(for base: String) -> Record? {
        store.read(.clientCertificate, as: Record.self).flatMap { $0.instance == base ? $0 : nil }
    }

    /// The identity, and the key and certificate it is made of, whichever way they were added.
    private func removeIdentity() {
        for itemClass in [kSecClassIdentity, kSecClassKey, kSecClassCertificate] {
            SecItemDelete([kSecClass: itemClass, kSecAttrLabel: label] as CFDictionary)
        }
    }
}
