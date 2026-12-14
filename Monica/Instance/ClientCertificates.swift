// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Security

/// Why a certificate file could not be opened.
enum CertificateImportError: Error, Equatable {
    case wrongPassphrase
    /// Not a PKCS#12 file, damaged, or without a private key.
    case notACertificate
}

/// What to present to an instance: nothing, the certificate, or a certificate that is saved but
/// can no longer be read.
enum CertificateCredential: Sendable {
    case none
    case unavailable
    case ready(URLCredential)
}

/// Where `MonicaClient` asks which certificate to present to the instance it talks to.
protocol CertificateSource: Sendable {
    func credential(for base: String) -> CertificateCredential
}

/// No certificate for anybody: the default of every client.
struct NoCertificate: CertificateSource {
    func credential(for _: String) -> CertificateCredential {
        .none
    }
}

/// A certificate just opened from a file, in memory only, until the address it is chosen for is
/// checked and saved. Also the source of a check made with it.
final class PendingCertificate: CertificateSource, @unchecked Sendable {
    // Immutable after init, and the Security objects are thread safe: safe to share.
    let name: String
    let identity: SecIdentity
    let credential: URLCredential

    init(name: String, identity: SecIdentity, chain: [SecCertificate]) {
        self.name = name
        self.identity = identity
        credential = URLCredential(identity: identity, certificates: chain.isEmpty ? nil : chain, persistence: .none)
    }

    func credential(for _: String) -> CertificateCredential {
        .ready(credential)
    }
}

/// Keeps the client certificate of the saved instance. A protocol only so tests can replace the
/// Keychain.
protocol ClientCertificates: CertificateSource {
    /// Opens a PKCS#12 file. Nothing is kept.
    func open(_ file: Data, passphrase: String) throws(CertificateImportError) -> PendingCertificate
    /// Replaces the saved certificate with `pending`, for the instance `base`.
    func save(_ pending: PendingCertificate, for base: String) throws
    /// Erases the saved certificate, whichever instance it belongs to.
    func erase()
    /// The name of the certificate saved for `base`; nil when none, or when it is for another instance.
    func name(for base: String) -> String?
}

/// The answer to a TLS challenge: the certificate only for a client-certificate challenge from the
/// instance's own origin (same scheme, host and port), and the system's default for everything
/// else, so the server's own certificate is validated as ever and no other host ever sees ours.
func clientCertificateAnswer(
    to space: URLProtectionSpace, base: String, credential: CertificateCredential
) -> (URLSession.AuthChallengeDisposition, URLCredential?) {
    guard space.authenticationMethod == NSURLAuthenticationMethodClientCertificate,
          case let .ready(credential) = credential,
          let baseURL = URL(string: base),
          let challenged = URL(string: "\(space.protocol ?? "")://\(space.host):\(space.port)"),
          let expected = origin(of: baseURL), origin(of: challenged) == expected
    else { return (.performDefaultHandling, nil) }
    return (.useCredential, credential)
}

/// A file the person picked: read while the system lets the app, then released.
func readPickedFile(_ url: URL) -> Data? {
    let isScoped = url.startAccessingSecurityScopedResource()
    defer {
        if isScoped {
            url.stopAccessingSecurityScopedResource()
        }
    }
    return try? Data(contentsOf: url)
}
