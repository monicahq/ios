# Feature Specification: Client certificate (mTLS) for an instance

**Feature Branch**: `2026-12-14-client-certificate`

**Created**: 2026-12-14

**Status**: Draft

**Input**: User description: "fais comme la pr 48 de android, mais avec le design system pour ios"
(Android PR 48, "use a client certificate with an instance", closes
[monica#8203](https://github.com/monicahq/monica/issues/8203): a Monica instance sits behind a
reverse proxy that requires a client certificate; the person chooses a certificate in the instance
sheet and the app presents it on every request to that instance. Here the same, drawn with the
Monica design system of this app and the iOS controls.)

**Builds on**: `specs/001-welcome-screen` (the instance sheet), `specs/002-login-registration`
(checking an instance, signing in, one session per instance, isolation between instances) and
`specs/004-offline-reading` (what an unreachable instance leaves readable).
**Android**: `specs/025-mtls-client-certificate` in `monicahq/android` (PR 48, merged). Same
behaviour, same words, same keys in the String Catalog where a text exists there.

**Web app**: nothing to read there: a client certificate is presented by the browser itself, so the
web app has no screen for it. This is a mobile-specific feature. No new API endpoint is needed: the
certificate only changes how the app reaches the instance, never what it asks.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Use an instance that requires a client certificate (Priority: P1)

A person runs Monica behind a reverse proxy that only lets in devices presenting a certificate. They
have their certificate as a file (a `.p12` or `.pfx` file, with its passphrase), in Files, iCloud
Drive or AirDropped to the phone. In the instance sheet they type their server's address, choose
"Client certificate", pick the file in the system file picker, type its passphrase once, and save.
The app checks the instance with that certificate, then signs in and loads everything with it, as it
does for any other instance.

**Why this priority**: Without it these instances are unreachable: every request is refused by the
proxy before it reaches Monica. It is the whole request of the issue.

**Independent Test**: Against a test server that refuses any connection without a trusted client
certificate, choose the certificate in the instance sheet, save, sign in and open the vaults. Repeat
without choosing it and check the app says the instance wants a certificate.

**Acceptance Scenarios**:

1. **Given** the instance sheet is open with a self-hosted address, **When** the person looks at it,
   **Then** under the address it offers an optional "Client certificate" row, which says "None"
   until one is chosen.
1a. **Given** the sheet shows the default instance (`app.monicahq.com`), or the person types its
   address, **When** they look at it, **Then** the "Client certificate" row is not shown, and it
   appears as soon as the address becomes a self-hosted one.
2. **Given** the person taps "Client certificate", **When** the system file picker opens and they pick
   a certificate file, **Then** a passphrase prompt in the app's own style asks for it, and once it
   is accepted the sheet shows the certificate's name (its common name) and an action to remove it.
3. **Given** a file that is not a certificate, or a wrong passphrase, **When** the person confirms,
   **Then** the sheet says so, without leaving, and the person can retype the passphrase or pick
   another file. Nothing is kept from a refused file.
4. **Given** an address that requires a certificate and a certificate was chosen, **When** the
   person saves, **Then** the check succeeds, the address and the certificate are saved together,
   and the sheet closes.
5. **Given** an instance saved with a certificate, **When** the person signs in, uses the app and
   renews their session, **Then** every call to the instance presents the certificate (check, token
   exchange and renewal, sign-out, API calls, photos and files) and nothing needs to be chosen or
   typed again.
6. **Given** an instance saved with a certificate, **When** the app is closed, the phone restarted
   and unlocked, and the app reopened, **Then** the certificate is still used without choosing it
   again.

---

### User Story 2 - Clear messages when the certificate is the problem (Priority: P1)

When the proxy refuses the connection, the person is told that the certificate is the cause and
what to do, instead of the generic "can't reach your instance".

**Why this priority**: With a proxy, a missing, expired or untrusted certificate looks like a dead
server. Without a precise message people cannot tell whether to fix the server, the certificate or
the app.

**Independent Test**: Against test servers that refuse the connection for each reason, check the
message the sheet and the signed-in screens show.

**Acceptance Scenarios**:

1. **Given** the instance requires a certificate and none is chosen, **When** the person saves or
   uses the app, **Then** the message says the instance requires a client certificate and offers
   to choose one.
2. **Given** a certificate was chosen but the instance does not accept it (expired, not trusted by
   the proxy, wrong one), **When** the connection is refused, **Then** the message says the
   certificate was not accepted and offers to choose another.
3. **Given** the certificate kept by the app can no longer be read (the phone was restored, the app's
   secure storage was reset), **When** the app needs it, **Then** the message says the certificate is
   no longer available and offers to choose it again. The person is not signed out and nothing they
   have on the phone is erased because of it.
4. **Given** the check fails because of the certificate, **When** the sheet shows the message,
   **Then** the previous instance, its session and its certificate stay untouched.

---

### User Story 3 - Change or remove the certificate (Priority: P2)

A person whose certificate was renewed picks the new file; a person whose proxy no longer asks for
one removes it. They do it from the same instance sheet.

**Why this priority**: Certificates expire, usually every year; people must be able to keep using the
app without installing it again. It comes after the first use because that already works without it.

**Independent Test**: With a saved certificate, choose another, then remove it, and check which one
each request presents.

**Acceptance Scenarios**:

1. **Given** an instance saved with a certificate, **When** the person opens the sheet and chooses
   another certificate without changing the address, **Then** the instance is checked with the new
   certificate, and only once it succeeds is it saved and the old one erased. The session on this
   instance stays signed in.
2. **Given** an instance saved with a certificate, **When** the person removes it and saves,
   **Then** the app stops presenting it and erases it from the phone. If the instance requires one,
   the message of User Story 2 appears.
3. **Given** the new certificate fails the check, **When** the person tries to save, **Then** the
   previous certificate and the session stay untouched.

---

### User Story 4 - A certificate belongs to one instance only (Priority: P2)

A certificate is meant for one server. When the person switches to another instance or goes back to
the default one, the certificate of the previous instance is erased and never presented to the new
one.

**Why this priority**: Presenting an organisation's certificate to a server run by someone else
would identify the person to it. This is the isolation rule of `specs/002-login-registration`
applied to the certificate.

**Independent Test**: Save instance A with a certificate, switch to instance B (and to the default
instance) using a recording test server, and check B never received the certificate and that the
sheet shows "None".

**Acceptance Scenarios**:

1. **Given** instance A is saved with a certificate, **When** the person saves a different address,
   **Then** after the sign-out warning of `specs/002-login-registration` the certificate of A is
   erased, and the sheet shows "None" for B until they choose one.
2. **Given** a certificate is saved, **When** the person chooses "Reset to default", **Then** the
   certificate is erased.
3. **Given** a request for A is still in flight when the person switches to B, **When** it
   finishes, **Then** its result is discarded and the certificate was never presented to B.
4. **Given** the person signs out but keeps the same instance, **When** they open the sheet,
   **Then** the certificate is still chosen, since the instance has not changed.

---

### Edge Cases

- The proxy asks for a certificate on the sign-in page too. Sign-in happens in the system's web
  authentication session (`specs/002-login-registration`), which presents the certificates the phone
  (Safari) is configured with, not the one chosen in the app. The sheet tells the person the browser
  must also be able to use that certificate (installed as a profile on the phone), and the sign-in
  step reports a refusal as a certificate problem, not a dead server.
- The proxy requires a certificate only on some paths, or the instance itself answers with a
  certificate error page: any refusal is reported as in User Story 2.
- The certificate file holds a chain or several identities: only the one with a private key is kept;
  a file without any is refused with the message of scenario 3 of User Story 1.
- The app never stores the passphrase, and never keeps the file: only the certificate and its key,
  in the phone's secure storage, once the passphrase has opened the file.
- The phone is locked after a restart: requests made before the first unlock cannot read the
  certificate; background work waits for the unlock and nothing is reported as a certificate error.
- The certificate expires while the person is signed in: requests fail with the "not accepted"
  message; the person stays signed in and choosing a new certificate resumes everything.
- Going offline: reading what was already loaded works as before; the certificate plays no part.
- A debug build with `http://` addresses: no certificate applies, since there is no TLS; the row is
  unavailable for such an address.
- The person leaves the file picker without choosing, or rotates the phone, or the app goes to the
  background while choosing: the sheet keeps what they typed and nothing is changed.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The instance sheet MUST offer an optional "Client certificate" row for a self-hosted
  address being edited, showing "None" or the name of the chosen certificate. It MUST NOT be shown for
  the default instance (the hosted service, `app.monicahq.com`), including when its address is typed
  by hand, and the app MUST NOT present a certificate to it.
- **FR-002**: The person MUST be able to choose a certificate file in the system's file picker,
  open it with its passphrase, and remove the choice.
- **FR-003**: The app MUST NOT keep the certificate file or the passphrase. It keeps the certificate
  and its private key only in the phone's secure storage, readable only by the app, only on this
  phone, never synced to iCloud and never in a backup or device transfer.
- **FR-004**: When a certificate is chosen for an instance, the app MUST present it on every
  connection to that instance: the check, sign-in token exchange, renewal, sign-out, API calls,
  photos and files.
- **FR-005**: The app MUST present the certificate only to the instance it was chosen for (same
  scheme, host and port), never to another host, including a host the instance redirects or links
  to.
- **FR-006**: Saving MUST check the instance with the chosen certificate first and save the address
  and the certificate together only when the check succeeds. A failed check changes nothing.
- **FR-007**: The app MUST tell apart and word differently: the instance requires a certificate and
  none is chosen; the instance does not accept the chosen certificate; the chosen certificate is no
  longer available on the phone. Each message offers to choose a certificate.
- **FR-008**: A certificate problem MUST NOT sign the person out, end their session, or erase the
  copy kept for offline reading. It is a connection problem, not a session problem.
- **FR-009**: The certificate MUST be erased when the instance changes (another address, or the
  default instance restored), together with the sign-out `specs/002-login-registration` already
  requires. It is kept when the person only signs out, and when a session ends on its own: it is a
  setting of the instance, not data of the session.
- **FR-010**: The sheet MUST explain that the browser used to sign in must also be able to use the
  certificate, and that the app's certificate does not configure the browser.
- **FR-011**: The certificate MUST survive restarts of the app and of the phone, and MUST NOT appear
  in logs, crash reports or the Logs page.
- **FR-012**: The row MUST NOT be offered for an address without HTTPS.
- **FR-012a**: The row is hidden, and any certificate chosen is dropped, when the address being
  edited becomes the default instance, so a certificate chosen for a self-hosted address is never
  saved with the hosted service.
- **FR-013**: Every text MUST exist in English and French, and the new controls MUST be drawn with the
  Monica design system as the rest of the instance sheet (the `Theme` colours and button styles, the
  opaque full-height sheet, system text styles, native file picker) and meet `docs/accessibility.md`:
  a name, a role and a state for the row, its remove action and the passphrase prompt, 44 by 44 pt
  targets, errors announced by VoiceOver, no information by colour alone, readable at the largest
  Dynamic Type size, Reduce Motion respected.

*Offline reading (Principle 8)*: nothing new is read from the instance, so no screen needs a new
copy. The certificate is a local setting that holds no instance data; it is erased with the session
as FR-009 says, while the offline copy keeps its own rules.

### Key Entities *(include if feature involves data)*

- **Instance certificate**: the client certificate and private key the person chose for the saved
  instance, with the name shown in the sheet, or nothing. It belongs to exactly one instance address
  and disappears with it. Kept in the phone's secure storage, never in the app's own files.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A person who already has the certificate file on the phone gets from the instance
  sheet to a signed-in vault list on a certificate-protected instance in under 3 minutes, without
  leaving the app other than for the file picker and the sign-in browser.
- **SC-002**: 100% of the app's connections to a certificate-protected instance present the chosen
  certificate, and 0 connections to any other host present it.
- **SC-003**: In every refusal case of User Story 2, the person is told the certificate is the cause
  and can choose another one in at most 2 taps, without signing in again.
- **SC-004**: After a certificate is removed, expires or becomes unavailable, 0 sessions are ended
  and 0 offline copies are erased because of it.
- **SC-005**: Every state of the new controls is usable with VoiceOver and at the largest Dynamic
  Type size, in light and dark.

## Assumptions

- iOS offers apps no list of the certificates installed on the phone (unlike Android's system
  chooser), so the certificate comes from a `.p12` / `.pfx` file picked in Files. This is the one
  deliberate difference with the Android spec, whose FR-003 (never store the key) cannot hold here:
  the key lives in the app's own secure storage instead, never as a file, never with its passphrase.
- The hosted service is public and does not ask for a client certificate, so the row is not offered
  there. Certificate-protected instances are private, self-hosted ones.
- The proxy checks the certificate; Monica itself only sees the requests the proxy lets through, so
  the Monica server and its API need no change.
- Only one certificate is chosen per saved instance, and only one instance is saved at a time
  (`specs/002-login-registration`).
- The browser used for sign-in is configured by the person (or their organisation, for instance with
  a profile) to present the certificate; the app cannot do it for the browser.
- Trusting a private certificate authority for the *server's* certificate is a different need and is
  out of scope.
