---
description: "Tasks for Client certificate (mTLS) for an instance"
---

# Tasks: Client certificate (mTLS) for an instance

**Input**: Design documents from `specs/022-client-certificate/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/internal-interfaces.md, quickstart.md

**Tests**: Swift Testing in `MonicaTests`, with fakes, written with the code (Principle III). No UI
tests (Principle IV): previews and a check by hand. Every new Swift file starts with the SPDX notice.

**Format**: `[ID] [P?] [Story] Description`. `[P]` = another file, no dependency on an unfinished task.

## Phase 1: Setup

- [X] T001 Generate a throwaway test certificate (self-signed, `openssl`, passphrase `test`, valid 100
  years) and add it as base64 in `MonicaTests/Support/TestCertificate.swift` (with a second one signed
  by another key for "not accepted" tests if needed). Declare nothing in `REUSE.toml`: the Swift file
  carries the SPDX header.

## Phase 2: Foundational (blocks every story)

- [X] T002 In `Monica/Instance/ClientCertificates.swift`: `CertificateImportError`, `PendingCertificate`,
  `CertificateCredential`, protocol `ClientCertificates` (contracts), a `NoClientCertificates` default,
  and the pure `clientCertificateDisposition(protectionSpace:base:credential:)`.
- [X] T003 [P] In `Monica/Instance/Instance.swift`: `showsCertificateChoice(_ draft:allowsHTTP:)`.
- [X] T004 [P] In `Monica/Auth/AuthError.swift`: cases `certificateRequired`, `certificateRejected`,
  `certificateUnavailable` with message keys; map `URLError.clientCertificateRequired` /
  `.clientCertificateRejected` to them (other server-trust codes stay `.certificate`); add the three to
  `isNetwork`.
- [X] T005 [P] Add to `Monica/Resources/Localizable.xcstrings`, English and French, the keys of
  `contracts/internal-interfaces.md` (Android's wording for the shared ones; the four new iOS keys
  written in the same register).
- [X] T006 [P] In `MonicaTests/Support/Fakes.swift`: `FakeClientCertificates` (in-memory, can be set
  "unavailable", counts `erase()` / `save` calls).
- [X] T007 In `Monica/Auth/MonicaClient.swift`: `init(base:configuration:certificates:)` (default none);
  the session delegate answers the client-certificate challenge with
  `clientCertificateDisposition` and default handling for every other method; a certificate error
  from a request is reported `.certificateUnavailable` when `credential(for:)` is `.unavailable`.
- [X] T008 [P] Tests in `MonicaTests/Auth/AuthErrorCertificateTests.swift` (mapping, `isNetwork`,
  messages exist in en and fr) and `MonicaTests/Instance/InstanceTests.swift` (`showsCertificateChoice`:
  self-hosted https yes; default instance, typed by hand with a slash or capitals no; `http` no;
  invalid no).
- [X] T009 [P] Tests in `MonicaTests/Auth/MonicaClientCertificateTests.swift`: the disposition gives
  the credential for the instance's origin (explicit default port too), nothing for another host, port,
  scheme or a redirect target, default handling for server trust; "unavailable" maps to
  `.certificateUnavailable`.

**Checkpoint**: the client can present a certificate; nothing stores one yet.

## Phase 3: User Story 1 - Use an instance that requires a certificate (P1) 🎯 MVP

**Independent Test**: quickstart steps 1 to 5.

- [X] T010 [US1] `Monica/Instance/KeychainClientCertificates.swift`: `open` (`SecPKCS12Import`,
  `wrongPassphrase` on `errSecAuthFailed`, `notACertificate` otherwise or without identity, name from
  the certificate's common name, remove any Keychain item the import added), `save` (identity item +
  `SecretKey.clientCertificate` record, `AfterFirstUnlockThisDeviceOnly`, replace the previous one),
  `erase`, `name(for:)`, `credential(for:)`. Add `SecretKey.clientCertificate` in `SecretStore.swift`
  and erase the identity in the fresh-install wipe.
- [X] T011 [P] [US1] Tests `MonicaTests/Instance/ClientCertificatesTests.swift` against the simulator's
  Keychain with the test certificate (unique service per test, cleaned up): opens, wrong passphrase,
  garbage file, no leftover item after a refused open, save then `credential` for the same address,
  nil for another, replaced by a second save, erase, survives a new instance of the store.
- [X] T012 [US1] `Monica/Instance/InstanceChecker.swift`: take `certificates` and an optional candidate
  (`check(draft:certificate:)`), pass them to the client it builds.
- [X] T013 [US1] `Monica/Auth/SessionManager.swift`: take `certificates`, give it to the three
  `MonicaClient(...)` it creates (sign-in exchange, session client, revocation).
- [X] T014 [US1] `Monica/Welcome/WelcomeUiState.swift` + `WelcomeViewModel.swift`: `CertificateChoice`
  in `InstanceSheetState` (initial `unchanged(name)` from `certificates.name(for:)`),
  `certificateFilePicked(_:)` (reads the file, state `askingPassphrase`),
  `submitCertificatePassphrase(_:)` (imports; `chosen` or the error in the state),
  `cancelCertificate()`, and `saveInstance()` checking with the candidate then saving address and
  certificate together. `showsCertificate` follows the draft (hides the row when it becomes the
  default instance or non-https, dropping a candidate: FR-012a).
- [X] T015 [US1] `Monica/MonicaApp.swift`: create the `KeychainClientCertificates`, pass it to the
  checker, `SessionManager` and the view model.
- [X] T016 [US1] `Monica/Welcome/InstanceSheetView.swift`: stateless `CertificateRow` under the address
  field, drawn with `Theme` (label, value "None" or the name, a `Choose a certificate` button using
  `OutlinedButtonStyle`, the help text in `Color.muted`), `fileImporter` for `.pkcs12`, and the
  inline passphrase step (`SecureField` with `monicaField`, "Add" and "Cancel" buttons, error with
  `ErrorText`). The passphrase lives in a local `@State`. 44 pt targets, wraps at accessibility sizes.
- [X] T017 [P] [US1] Previews of the row in `InstanceSheetView`: none, asking passphrase, wrong
  passphrase, chosen, light, dark and `.accessibility5`, French.
- [X] T018 [US1] Tests `MonicaTests/Welcome/WelcomeViewModelCertificateTests.swift`: row hidden for the
  default instance and shown for a self-hosted one (and when the draft is typed by hand); file picked
  then right passphrase gives `chosen`; wrong passphrase and not-a-certificate give their error and
  keep the sheet; save with a candidate checks with it, then saves address and certificate together
  and closes; every cleanup of a refused file leaves the store untouched.
- [X] T019 [P] [US1] Tests `MonicaTests/Instance/InstanceCheckerCertificateTests.swift`: the check
  presents the candidate, else the saved certificate for that address, never one saved for another
  address.

**Checkpoint**: an instance behind a proxy can be saved, signed in to and used. MVP.

## Phase 4: User Story 2 - Clear messages (P1)

**Independent Test**: quickstart steps 2 and 6.

- [X] T020 [US2] `InstanceChecker`: a `400`, `403`, `495` or `496` answer to `/api/v1/status` that is
  not Monica's JSON is `.certificateRequired` (no certificate) or `.certificateRejected` (one given);
  other statuses keep their meaning.
- [X] T021 [US2] Make sure the sheet announces the new messages (`refusals` already does) and that
  `WelcomeViewModel` shows them for the check and for sign-in (`state.signIn = .failed(error)`).
- [X] T022 [P] [US2] Tests: checker maps the proxy answers and the transport errors; the refusal keeps
  the previous instance, session and certificate (`FakeClientCertificates` shows no `save` / `erase`);
  a certificate error on renewal and on logout keeps the session and the pending revocation and
  erases no offline copy (`SessionManagerRenewalTests`, `SessionManagerLogOutTests` style);
  "unavailable" gives `.certificateUnavailable`.

## Phase 5: User Story 3 - Change or remove the certificate (P2)

**Independent Test**: quickstart step 6.

- [X] T023 [US3] `WelcomeViewModel.removeCertificate()` (`removed`, or back to the saved one when
  undoing a candidate) and save semantics: `chosen` replaces the saved one only after a successful
  check; `removed` erases on a successful save. The row shows "Choose another certificate" when one is
  present and a remove button named "Remove the client certificate".
- [X] T024 [P] [US3] Tests: change without touching the address keeps the session
  (`generation` unchanged) and erases the old one only after the check; a failed check leaves old
  certificate and session; remove then save erases and presents nothing afterwards.

## Phase 6: User Story 4 - One instance only (P2)

**Independent Test**: quickstart step 7.

- [X] T025 [US4] `WelcomeViewModel.saveInstance()`: when the address changes and no candidate was
  chosen, erase the certificate (with the pending sign-in forgotten as today); "Reset to default" and
  a draft turning default drop candidate and removal and erase on save.
- [X] T026 [P] [US4] Tests: switch address erases and the new row says "None"; reset to default erases;
  sign-out keeps it; a request for A finishing after the switch to B is discarded
  (`generation`) and never got a credential for B (`credential(for: B)` is `.none`).

## Phase 7: Polish

- [X] T027 (reviewer run, its findings fixed; Inspector audit and VoiceOver still to do by hand) Run the `accessibility-reviewer` agent on `InstanceSheetView.swift` and fix findings; audit
  the sheet with the Accessibility Inspector; check VoiceOver, largest Dynamic Type, Reduce Motion,
  light and dark by hand (quickstart step 8).
- [ ] T028 Run quickstart steps 1 to 7 against a real proxy; note in the PR how iOS reported a missing
  certificate (research R5) and whether `SecPKCS12Import` left a Keychain item (research R1); adjust
  the research notes if either differs.
- [X] T029 Update `docs/architecture.md` (network and secrets sections), `README.md` if it lists
  settings, and add a line to `docs/FEATURES.md` (`feature-documentator` skill).
- [X] T030 Run the definition of done (`definition-of-done` skill): `xcodegen generate && swiftformat .
  && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` (80%), release build.

## Dependencies

T001 → T011, T018, T019 · T002 → T007, T010 · T004, T005 → T016, T020 · Phase 2 → every story ·
US1 → US2, US3, US4 (they extend its view model and sheet) · US2, US3, US4 are independent of each
other.

## Parallel examples

T003, T004, T005, T006 together after T002 starts; T008 and T009 together; T011, T017, T019 together
once T010 to T016 exist.
