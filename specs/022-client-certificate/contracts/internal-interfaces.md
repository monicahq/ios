# Internal interfaces: Client certificate (mTLS) for an instance

The app has no new server endpoint. These are the seams the tests rely on.

```swift
/// What a client asks for at challenge time; `PendingCertificate` and `NoCertificate` are sources too.
protocol CertificateSource: Sendable {
    func credential(for base: String) -> CertificateCredential
}

/// Keeps the client certificate of the saved instance. A protocol so tests use a fake.
protocol ClientCertificates: CertificateSource {
    /// Opens a PKCS#12 file. Nothing is kept.
    func open(_ file: Data, passphrase: String) throws(CertificateImportError) -> PendingCertificate
    /// Replaces the saved certificate with `pending`, for the instance `base`.
    func save(_ pending: PendingCertificate, for base: String) throws
    /// Erases the saved certificate, whatever instance it belongs to.
    func erase()
    /// Name of the certificate saved for `base`, nil when none (or for another instance).
    func name(for base: String) -> String?
}

enum CertificateCredential { case none, unavailable, ready(URLCredential) }
```

- `MonicaClient.init(base:configuration:certificates:)` — the client asks its `CertificateSource`
  `credential(for: base)` at challenge time; default `certificates` is "none" so existing
  call sites and tests are unchanged.
- `InstanceChecker.check(draft:certificate:)` — a `PendingCertificate` (chosen) or `NoCertificate`
  (removed) replaces the saved certificate for that check only.
- `showsCertificateChoice(_ draft: String) -> Bool` — pure.
- `clientCertificateDisposition(protectionSpace:base:credential:)` — pure; the only place that
  decides whether a challenge gets the certificate.
- `AuthError.certificateRequired | .certificateRejected | .certificateUnavailable`, each with a
  message key (`auth_error_certificate_required`, `_rejected`, `_unavailable`).
- `WelcomeViewModel`: `certificateFilePicked(_ url: URL)`, `submitCertificatePassphrase(_:)`,
  `cancelCertificate()`, `removeCertificate()`; `saveInstance()` saves the address and the certificate
  together.

## Strings (shared keys with Android, English and French)

`instance_certificate_label`, `_none`, `_choose`, `_choose_other`, `_remove`, `_help`,
`auth_error_certificate_required`, `_rejected`, `_unavailable`; new on iOS:
`instance_certificate_passphrase`, `_add`, `_wrong_passphrase`, `_not_a_certificate`.
