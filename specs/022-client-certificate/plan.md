# Implementation Plan: Client certificate (mTLS) for an instance

**Branch**: `2026-12-14-client-certificate` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/022-client-certificate/spec.md`

## Summary

A person whose instance sits behind a proxy asking for a client certificate picks a `.p12` file in
the instance sheet, types its passphrase once, and the app presents that certificate on every
request to that instance. iOS has no chooser of installed certificates, so the file is opened once
(`SecPKCS12Import`), its identity (certificate + private key) is kept in the Keychain, and the file
and the passphrase are forgotten. `MonicaClient` answers the TLS client-certificate challenge of
its session with that identity, only when the challenge is for the instance's own origin. The
instance check takes an optional *candidate* certificate so saving checks first and changes
nothing on failure. Three new `AuthError` cases (required, rejected, unavailable) tell the
person what to do and are treated like network errors, never as a session end. The sheet gets one
row, drawn with the Monica `Theme`, between the address field and the buttons.

## Technical Context

**Language/Version**: Swift 6 language mode, iOS 18 minimum, SwiftUI, Observation

**Primary Dependencies**: Foundation (`URLSession`, `URLCredential`), Security (`SecPKCS12Import`,
Keychain), UniformTypeIdentifiers (`.pkcs12`), SwiftUI `fileImporter`. No new package.

**Storage**: Keychain only: the identity as an `kSecClassIdentity` item, and a small record
(instance address + display name) through the existing `SecretStore`. Both
`AfterFirstUnlockThisDeviceOnly`, no iCloud sync.

**Testing**: Swift Testing in `MonicaTests`, with fakes (`FakeClientCertificates`); the real
Keychain implementation is tested in the simulator with a throwaway test certificate; the TLS
challenge decision is a pure function tested directly.

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile-app (single Xcode target `Monica`, tests `MonicaTests`)

**Performance Goals**: none specific; the identity is read from the Keychain at handshake time on
the session's delegate queue, never on the main actor.

**Constraints**: the certificate never goes to another origin; file and passphrase never stored;
a certificate problem never ends a session or erases the offline copy.

**Scale/Scope**: one certificate for the one saved instance; one new row in one sheet.

## Constitution Check

*GATE: passed before research, re-checked after design.*

| Principle | Status |
|---|---|
| I. Simple | One new protocol (`ClientCertificates`), needed by the tests to replace the Keychain, like `SecretStore`. No new package, target or layer. |
| II. Apple practices | `URLSession` challenge handling, Keychain, `fileImporter`; view model with one `state`, stateless sheet, injected dependencies, no `!`. |
| III. Unit tested | View model, checker, client challenge decision, error mapping, Keychain implementation: all with tests (see tasks). |
| IV. Thin UI, no UI tests | The row only draws `InstanceSheetState.certificate`; every decision is in the view model; previews cover each state. |
| V. Native only | Yes. |
| VI. Multilingual | Keys shared with Android (`instance_certificate_*`, `auth_error_certificate_*`), English and French. |
| VII. Accessible | Row is one labelled control with value and button traits; remove is a separate 44 pt button; errors announced; wraps at accessibility sizes. Reviewed by `accessibility-reviewer`. |
| VIII. Offline | No instance data read; the certificate is a setting, not erased with the copy (see spec FR-009). A certificate error is a connection error, so offline reading is unchanged. |
| Security standard | "No certificates in the repository": the only certificate is a throwaway self-signed test fixture with no value, declared in `REUSE.toml`; recorded in Complexity Tracking. |

No violation to justify except the fixture below.

## Project Structure

### Documentation (this feature)

```text
specs/022-client-certificate/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── internal-interfaces.md
├── checklists/requirements.md
└── tasks.md
```

### Source Code (repository root)

```text
Monica/
├── Instance/
│   ├── ClientCertificates.swift          # NEW protocol, PendingCertificate, CertificateImportError, challenge decision
│   ├── KeychainClientCertificates.swift  # NEW real implementation (SecPKCS12Import + Keychain)
│   ├── Instance.swift                    # + showsCertificateChoice(_:)
│   └── InstanceChecker.swift             # + candidate certificate, proxy refusals
├── Auth/
│   ├── MonicaClient.swift                # + answers the client-certificate challenge
│   ├── SessionManager.swift              # + passes certificates to its clients
│   ├── SecretStore.swift                 # + SecretKey.clientCertificate, fresh-install wipe
│   └── AuthError.swift                   # + required / rejected / unavailable
├── Welcome/
│   ├── WelcomeUiState.swift              # + InstanceSheetState.certificate
│   ├── WelcomeViewModel.swift            # + choose / passphrase / remove, save together
│   └── InstanceSheetView.swift           # + CertificateRow, file importer
├── MonicaApp.swift                       # wiring
└── Resources/Localizable.xcstrings       # + keys, en and fr

MonicaTests/
├── Instance/ClientCertificatesTests.swift, InstanceCheckerCertificateTests.swift
├── Auth/MonicaClientCertificateTests.swift, AuthErrorCertificateTests.swift
├── Welcome/WelcomeViewModelCertificateTests.swift
└── Support/Fakes.swift                   # + FakeClientCertificates, test certificate
```

**Structure Decision**: extend the existing `Instance/`, `Auth/` and `Welcome/` folders; two new
files in `Instance/`, nothing else new in the app.

## Complexity Tracking

| Item | Why needed | Simpler alternative rejected |
|---|---|---|
| A test certificate (`.p12`, base64 in `MonicaTests/Support`) | The Keychain implementation can only be tested on a real identity. Self-signed, throwaway, passphrase `test`, expires in 100 years, protects nothing. | Testing only the fake: leaves the import and Keychain code, the heart of the feature, at 0% coverage. |
