# Feature Specification: Account Logs

**Feature Branch**: `2026-12-10-account-logs`

**Created**: 2026-12-10

**Status**: Draft

**Input**: User description: "je veux que dans les settings de l'app, on gere maintenant l'onglet
https://monica.test/settings/account/logs comme dans le web"

**Builds on**: `specs/017-settings-menu-profile` (the settings menu, where **Logs** is listed in the
**You** group and is today greyed out as not available yet), `specs/018-account-preferences` (the
last settings page made available, whose screen layout and bar this one follows) and
`specs/004-offline-reading` (offline copies).

**Same feature on Android**: none yet. This spec is the first.

**Web app reference** (Monica repo):
- `resources/views/app/settings/account/logs/index.blade.php` (the Logs page),
  `_log-row.blade.php` (one entry), `_email-sent-row.blade.php` (one email, opened in place),
  `emails.blade.php` (every email, "Browse all emails").
- `app/Http/Controllers/App/Settings/Account/Logs/LogController.php`, `EmailSentController.php`,
  `app/ViewModels/Settings/Account/Logs/LogsViewModel.php`, `app/Enums/EmailDeliveryStatusEnum.php`.

**What the web page holds**:
1. Page **Logs**.
2. Section **Activity** — "Every action that touched this account, newest first, with where it came
   from." A list with a **Load more** button under it. Each entry shows its author (a name, an address
   once the person left the account, or "The system"), the action's key (such as `vault_created`),
   the sentence describing it, when it happened (relative, such as "2 hours ago", with the exact
   moment available), and the address it came from, or "No address, so this was the application
   itself". When empty: "Nothing has happened yet" / "Every change to your account is written down
   here, with the time it happened and the address it came from."
3. Section **Emails sent** — "If one you expected never arrived, look here first. An entry still on
   its way means the mail service has not confirmed it yet. No entry at all means it was never sent."
   The five most recent emails. Each shows its subject, "To:" and the address, a status badge
   (**Delivered**, **On its way**, **Bounced**, **Marked as spam**) and "Sent :time". Opening one shows
   "We remove the links from this copy, since they have probably expired." and the copy that was sent.
   When there are more: **Browse all emails**, which opens the page **Emails sent** ("Every email we
   sent to your account, most recent first. Open one to read what was sent.", back link "Back to the
   logs"), a list with **Load more**. When empty: "No email has been sent yet" / "The
   emails we send you, such as sign-in links and password changes, appear here once they are sent,
   with whether they arrived."

Nothing on the page can be changed: both records are read only, on the web and in the API.

**API** (`resources/docs/api/08-logs.php`, `09-emails-sent.php`, `routes/api.php`): `GET /logs`
(paged, newest first; each entry has `author`, `action`, `parameters`, `description` in the account's
language, `source`, `ip_address`, `created_at`) and `GET /logs/{log}`; `GET /emails-sent` (paged, most
recently sent first, without the copy; `email_type`, `subject`, `email_address`, `delivery_status`,
`sent_at`, `delivered_at`, `bounced_at`, `complained_at`) and `GET /emails-sent/{id}` (adds `body`, the
copy with its links removed). No Monica change is needed for this feature.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See what happened on my account (Priority: P1)

From the settings menu, the person taps **Logs** (no longer greyed out). The screen shows the
**Activity** section: every entry of the account log, newest first, each with who did it, what was
done, when, and from which address. **Load more**, under the list, adds older entries.

**Why this priority**: The heart of the page: it lets a person check that nobody else touched their
account, or find when something changed.

**Independent Test**: Open the menu, tap Logs, compare the first entries with the web page of the same
account; tap Load more to see older ones.

**Acceptance Scenarios**:

1. **Given** a signed-in person, **When** they open the settings menu, **Then** Logs is enabled and
   tapping it closes the menu and opens the Logs screen, Logs highlighted as the open item; the bar
   carries the title "Logs" and the initials button that opens the menu, as on Profile and
   Preferences.
2. **Given** the screen opens, **Then** the section **Activity** shows its web description and the
   entries newest first, each with the author, the action's key, the sentence, the relative time
   ("2 hours ago") and the address, or "No address, so this was the application itself" when there is
   none, in the web's wording, in English and French.
3. **Given** more entries exist than are shown, **When** the person taps **Load more** under the
   list, **Then** the next ones load and are added below, with a visible loading state and the web's
   announcement ":count rows added", until none remain and the button goes.
4. **Given** an entry, **When** VoiceOver reads it, **Then** it is read as one element: author,
   sentence, when (with the exact date and time) and address; the action's key is not read twice.
5. **Given** an account with no entry, **Then** "Nothing has happened yet" and its explanation are
   shown.
6. **Given** the person pulls to refresh, **Then** the list is read again from the instance from the
   newest entry.

---

### User Story 2 - Check the emails Monica sent me (Priority: P2)

Below Activity, the section **Emails sent** shows the five most recent emails, each with its subject,
recipient, delivery status and when it was sent. Tapping one opens it to read the copy that was sent.
When there are more, **Browse all emails** opens the full list.

**Why this priority**: The web's answer to "my sign-in link never arrived"; second because it is
looked at less often than the activity.

**Independent Test**: Request a sign-in link on the web, open Logs, see the email at the top with
its status; open it and read its copy; tap Browse all emails and scroll.

**Acceptance Scenarios**:

1. **Given** the screen, **Then** the section **Emails sent** shows its web description and up to the
   five most recently sent emails, each with the subject, "To:" and the address, the status
   (Delivered, On its way, Bounced, Marked as spam) and "Sent :time".
2. **Given** an email, **When** it is tapped, **Then** a screen shows the subject, recipient, status
   and when it was sent, "We remove the links from this copy, since they have probably expired." and
   the copy as readable text (paragraphs kept, formatting removed, nothing that runs or loads
   content).
3. **Given** more than five emails, **Then** **Browse all emails** is shown and opens the screen
   **Emails sent** with its web description: every email, most recent first, with **Load more**,
   each opening as above.
4. **Given** no email was ever sent, **Then** "No email has been sent yet" and its explanation are
   shown, and no Browse all emails.
5. **Given** a status, **Then** it is never told by colour alone: the word is always shown and read.
6. **Given** an email whose subject or copy was not kept (an old record), **Then** the row and the
   email screen say so in a neutral way instead of showing an empty space.

---

### User Story 3 - Read my logs offline (Priority: P3)

Without a connection, the Logs screen shows the last copy of the entries and emails, says it is not
up to date and since when.

**Why this priority**: Required by the constitution (Principle VIII) for every screen showing instance
data.

**Independent Test**: Open Logs once online, go offline, reopen it, see the copy and the notice; try
to load more and open an email never opened before.

**Acceptance Scenarios**:

1. **Given** a copy and no connection, **When** Logs opens, **Then** it shows the copy at once and the
   "Not up to date. Last updated…" notice.
2. **Given** no connection, **When** the end of the copied entries is reached, **Then** in place of Load more a line says
   older entries need a connection, with a way to try again.
3. **Given** no connection, **When** an email whose copy was read before is opened, **Then** it is
   shown from the copy; **When** one never opened is tapped, **Then** the connection error is shown
   with a way to try again.
4. **Given** no copy and no connection, **Then** the connection error is shown as on other screens,
   with a way to try again.

---

### Edge Cases

- An action key the app does not know: it is shown as received, never an error; the sentence comes
  from the instance, already in the account's language.
- An entry made by the system: author "The system" (from the instance), no address, the web's
  sentence about the application itself.
- A person who left the account: the instance gives their former address as author; it is shown as is.
- IPv6 addresses (up to 45 characters) and long author names, subjects and recipients: they wrap,
  nothing is cut, at the largest Dynamic Type size.
- An email with no `sent_at` (an old record): no "Sent :time", ordered where the instance puts it.
- New entries arrive while the person scrolls: loading more never shows an entry twice nor skips one.
- The instance refuses the request (rate limit, server error): its message is shown and the shown
  entries stay.
- The person switches instance or logs out: only the current session's logs are ever shown, and the
  offline copy is erased with the others.
- The session expires or is revoked while on Logs: the app behaves as on every other screen.
- An email copy with links: the instance has already removed them; the app shows no link and opens
  nothing.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The settings menu's **Logs** item MUST be enabled and open the Logs screen, highlighted
  as the open item; the screen's bar MUST carry the title "Logs" and the same initials button as
  Profile and Preferences to open the menu.
- **FR-002**: The screen MUST show the sections **Activity** and **Emails sent**, in the web's order,
  with the web's titles, descriptions, empty states and wording in English and French, reusing the
  web's translations.
- **FR-003**: Each Activity entry MUST show the author, the action's key, the sentence, when it
  happened (relative, with the exact moment available to VoiceOver) and the address, or the web's
  sentence when there is none.
- **FR-004**: Activity MUST list the entries newest first and add older ones with **Load more**, as
  on the web, without duplicates or gaps, until none remain.
- **FR-005**: Emails sent MUST show up to the five most recently sent emails, each with subject,
  recipient, status word and sent time; **Browse all emails** MUST appear only when more exist and
  open the full list, which has **Load more**.
- **FR-006**: Opening an email MUST show its details, the web's note about removed links and its copy
  as plain readable text, rendered natively: no web view, no script, no remote content, no link.
- **FR-007**: Nothing on these screens can be created, changed or deleted.
- **FR-008**: Pull to refresh MUST read the first page of Activity and the recent emails again.
- **FR-009**: Every failed request MUST show and announce the instance's message (or the app's
  connection error) and keep what is already shown.
- **FR-010**: The screens MUST follow the offline rules: show the last copy (the first page of
  Activity, the recent emails and any email copy already read) at once with the "Not up to date. Last
  updated…" notice; loading more or opening an uncopied email offline says a connection is needed.
  The copy is erased with the others at every session end and after 30 days without contact.
- **FR-011**: Every part of the screens MUST meet the constitution's accessibility rules: headings for
  the page and its sections, each row read as one element with its full content, status words not
  carried by colour alone, the loading and end-of-list states announced, 44 by 44 pt targets, contrast
  in light and dark, the largest Dynamic Type size, Reduce Motion.

### Key Entities

- **Log entry**: an action done on the account: author, action key, sentence, source, address or none,
  moment. Read only, belongs to the account of the person signed in on one instance.
- **Email sent**: an email Monica sent for the account: type, subject or none, recipient, status
  (delivered, on its way, bounced, marked as spam), sent moment or none, and, when one is opened, its
  copy without links.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From the list of vaults, a person reaches their account's activity in 2 taps.
- **SC-002**: 100% of what the web Logs page and its Emails sent page show can be read from the phone,
  with the same entries in the same order.
- **SC-003**: A person checks whether their last sign-in email arrived in under 10 seconds from
  opening Logs.
- **SC-004**: Loading 200 entries never shows a duplicate, never skips one, and never blocks the
  screen while more load.
- **SC-005**: With VoiceOver, every entry, email, status and state change is announced with its full
  content.
- **SC-006**: Offline, the screen shows the last copy at once with the notice, and no screen stays
  blank.

## Assumptions

- The Monica side is done: the log and emails sent endpoints exist and are read only; no Monica change
  is needed.
- The web shows five entries per page with Load more; the app asks for more per page, which changes
  nothing but the number of taps and requests.
- The action key is shown as on the web (small, in a monospaced style) for people who match on it; it
  is decorative for VoiceOver, since the sentence already says what happened.
- The email copy may contain formatting; the app shows its text only, as the web's copy is meant to be
  read, not used (its links are already removed by the instance).
- The `source` of an entry (web, api, mcp…) is not shown, as on the web.
- Filtering or searching the log is out of scope, as on the web.
- Unit tests cover the Logs view model (load, paging, refresh, empty states, failures, offline), the
  email view model, the repository and the conversion of the email copy to text; screens stay
  stateless and are checked with previews and by hand (no UI tests).
