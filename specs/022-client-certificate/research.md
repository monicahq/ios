# Research: Client certificate (mTLS) for an instance

## R1. Where the certificate comes from on iOS

- **Decision**: a `.p12` / `.pfx` file picked with SwiftUI's `fileImporter` (`UTType.pkcs12`), opened
  with `SecPKCS12Import` and the passphrase the person types. The first identity of the file is
  kept; the file and the passphrase are dropped.
- **Rationale**: apps cannot list or choose from the phone's installed identities (Android's
  `KeyChain.choosePrivateKeyAlias` has no iOS counterpart); a profile-installed identity is
  reachable by Safari and MDM-managed apps only. Import is the one path open to every person.
- **Alternatives**: asking people to install a configuration profile (not readable by the app);
  asking for a PEM key and certificate (two files, no passphrase handling, worse for people).
- **Verified (simulator, iOS 26.1)**: `SecPKCS12Import` adds nothing to the Keychain: opening a file
  leaves it as it was (`ClientCertificatesTests`). Still to confirm on a device (quickstart step 7).
  `URLCredential(identity:certificates:)` crashes on an empty bridged array: `nil` is passed instead.

## R2. Presenting it with URLSession

- **Decision**: `MonicaClient`'s session delegate (already `NoRedirects`) also implements
  `urlSession(_:task:didReceive:completionHandler:)`. For `NSURLAuthenticationMethodClientCertificate`
  it answers `.useCredential(URLCredential(identity:certificates:persistence: .none))` only when the
  challenge's protection space host, port and `https` equal the instance origin; otherwise
  `.performDefaultHandling` (no certificate). Server-trust challenges keep the default handling, so
  the server's certificate is validated exactly as today.
- **Rationale**: this is Apple's mechanism; the check against the origin is the guarantee of FR-005.
  The credential is asked from `ClientCertificates` at challenge time through a closure, so a
  cached `MonicaClient` follows a changed or removed certificate without being rebuilt, and
  `invalidate()` still cuts everything on a switch (spec US4 scenario 3).
- **Alternatives**: one client per certificate (every caller would rebuild on change); a custom
  `URLProtocol` (cannot take part in TLS).
- **Pure function**: `clientCertificateDisposition(for:base:credential:)` takes the protection space
  and returns the disposition: tested without a network.

## R3. Checking a candidate before saving (FR-006)

- **Decision**: `InstanceChecker.check(draft:certificate:)` builds its short-lived client with a
  credential closure returning the candidate (`PendingCertificate`) when there is one, the saved
  one for that address otherwise. Nothing is written until the view model saves.
- **Rationale**: the check already builds its own client; only the closure differs.

## R4. Storing it (FR-003, FR-009, FR-011)

- **Decision**: `KeychainClientCertificates` keeps (a) the identity as a Keychain identity item
  labelled `com.monicahq.ios.client-certificate`, accessible `AfterFirstUnlockThisDeviceOnly`,
  never `kSecAttrSynchronizable`; (b) a record `{instance, name}` under `SecretKey.clientCertificate`
  in the existing `SecretStore`. `credential(for:)` answers only when the record's instance equals
  the asked address, so a missed erase still never presents it elsewhere. `wipeIfFreshInstall`
  also erases both (the Keychain outlives the app).
- **Rationale**: Keychain items are excluded from backups for `ThisDeviceOnly` and never reach a
  new phone; `AfterFirstUnlock` lets a background renewal read it. The identity is never logged.
- **Alternatives**: a file in Application Support (key at rest outside the Keychain, rejected).

## R5. Telling a certificate refusal from a dead server

1. **Transport**: `URLError.clientCertificateRequired` (-1206) and `.clientCertificateRejected`
   (-1205) exist; today `AuthError.init` folds them into `.certificate` (the *server's* certificate).
   They become `.certificateRequired` and `.certificateRejected`. Other server-trust codes stay
   `.certificate`.
2. **HTTP refusal by the proxy**: nginx answers `400` ("No required SSL certificate was sent"),
   Cloudflare `403`/`496`, others `495`/`496`. During the check only, a `400`, `403`, `495` or `496`
   answer to `/api/v1/status` that is not Monica's JSON is required (none chosen) or rejected (one
   chosen). Elsewhere these codes keep their meaning.
3. **Unavailable**: when a record exists for the address but the identity cannot be read, a
   required or rejected error is reported as `.certificateUnavailable`.
- **Known limit to verify on a device**: how iOS reports a missing certificate under TLS 1.3 (a
  closed connection can surface as `.secureConnectionFailed`, mapped to the generic certificate
  message). The sheet offers the row for every self-hosted address, so the person is not stuck.

## R6. Not a session error (FR-008)

- **Decision**: the three errors join `.unreachable` and `.timeout` in `AuthError.isNetwork`
  ("session kept, can be retried"). `SessionManager` already ends a session only for
  `.sessionExpired` / `.sessionEnded`; a pending revocation is kept while `isNetwork`.

## R7. Passphrase and file handling

- **Decision**: the view model reads the picked file (security-scoped access) into memory when
  chosen, asks the passphrase inline in the sheet, imports, and drops the bytes. A wrong passphrase
  (`errSecAuthFailed`) and a file with no identity are two import errors, each with its own message
  under the field. The passphrase is a local text field value, never in `InstanceSheetState`.

## R8. Browser sign-in (FR-010)

- **Decision**: the sheet's help text says the browser must also use the certificate (on iOS: a
  profile installed in Settings, used by Safari, which backs `ASWebAuthenticationSession`). The
  check made before opening the browser already uses the app's certificate and reports refusals.

## R9. Hiding it for the hosted service

- **Decision**: `showsCertificateChoice(_ draft:)` is false when the normalised draft equals
  `defaultInstanceURL`, is not `https`, or is invalid; true otherwise. The view model drops any
  candidate or removal when it turns false (FR-012, FR-012a).
