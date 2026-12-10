# Research: Account Logs

Nothing was left as NEEDS CLARIFICATION. The spec's choices (Emails sent included, `source` not
shown, no filter, the email copy as text only) were made from the web page. Android has no spec for
this page yet, so every decision is argued here.

## R1. What the API offers

**Decision**: use the existing, read-only endpoints as they are (see
[contracts/monica-api.md](contracts/monica-api.md)): `GET /logs`, `GET /emails-sent` and
`GET /emails-sent/{id}`. `GET /logs/{log}` is not used, because a row already carries everything the
entry has. No Monica change is needed.

Facts read from Monica's code, not only its documentation:

- Both lists are paged with `page` and `per_page` (from 1 to 100, 25 by default). They answer
  `meta.page`, `meta.per_page` and `meta.total`, which the existing `ApiPage` already decodes.
- `author` and `description` are worked out when the request is made, in the request's language.
  `URLSession` sends `Accept-Language` from the app's preferred localizations, as in
  `specs/018-account-preferences/research.md` R1, so the sentence reads in **the app's language**,
  like the rest of the app.
- The email `body` is HTML that the instance has already cleaned with HTML Purifier: `<a>` elements
  are forbidden and every `http(s)://` address is removed (`app/Actions/CreateEmailSent.php`). It may
  be null on an old record, as may `subject` and `sent_at`.
- `delivery_status` is one of `complained`, `bounced`, `delivered`, `sent`, and the instance has
  already worked out which one applies (`EmailDeliveryStatusEnum`). The app does not compute it again.

## R2. One repository for the page

**Decision**: a new `AccountLogsRepository` (`Monica/Data/Logs/`) with `cachedActivity()`,
`activity(page:)`, `cachedRecentEmails()`, `recentEmails()`, `emails(page:)`, `cachedEmail(id:)` and
`email(id:)`. It reads through `SessionManager.authorized` and writes the copy, as
`ProfileRepository` does.

**Rationale**: both records belong to the account and are shown on the same web page. They are read
only, so the repository holds no change logic. Splitting it into two repositories would duplicate
the copy access for no consumer.

**Alternative rejected**: extending `ProfileRepository`. It is the person's repository and keeps
their profile; the account log is a different record with its own copy.

## R3. The offline copy: schema V7, one record per part

**Decision**: `OfflineSchemaV7` adds one model, `CachedAccountPart`. It has the five sync fields
(`localID`, `serverID` nil, `syncState`, `serverUpdatedAt`, `syncedAt`), a `part` key and the JSON
`content`. It is the same shape as `CachedContactPart`, and the stage from V6 is lightweight. The
parts:

| `part` | Holds | Written when |
|---|---|---|
| `activity` | the first page of Activity (`[LogEntry]`, the total) | page 1 is answered |
| `emails` | the five most recent emails (`[EmailSent]`, the total) | the recent emails are answered |
| `email:<id>` | one email with its copy (`EmailSent` with `body`) | that email is opened online |

Later pages of Activity and of the full email list stay in memory: offline, the screen says that
older entries need a connection (spec, US3). At most **20** email copies are kept. When a 21st is
written, the one read least recently is deleted, so the copy cannot grow without limit. The
erasure at session end and after 30 days already deletes the whole store folder, so no new erasure
code is needed (Principle VIII: one place).

**Rationale**: replaced whole at each answer and never edited, so it is kept as JSON, as the contact
parts and the profile are. One model for three parts is simpler than three models.

**Alternatives rejected**: reusing `CachedContactPart` with an empty vault and contact (it misuses a
model whose meaning is a contact's page). Keeping every page that was loaded (the copy would grow
with every scroll, for entries nobody reads offline). Keeping everything in memory only (this would
break Principle VIII).

## R4. Loading more without duplicates or gaps

**Decision**: page numbers, as the API offers. Activity asks for **50** per page and the full email
list for **25**, so a long log needs half the requests of the web's 5. When a page arrives, its rows
are appended **without any id already shown**. The list is complete when a page is shorter than asked
or the rows shown reach `meta.total`. Pull to refresh starts again from page 1.

**Why no gap is possible**: the log is append only and emails are never deleted. A new row arriving
at the top while the person scrolls can only push rows down a page, which makes rows repeat, never
disappear. Dropping repeated ids removes them (SC-004).

**Trigger**: as on the web (`resources/views/components/list-panel.blade.php`), a **Load more** button
at the end of the list asks for the next page; it is not loaded by scrolling. On a phone this also keeps
the Emails sent section, which comes after Activity in the web's order, reachable however long the log
is. While a page loads, the footer shows a `ProgressView` with "Loading…". Once it is added, VoiceOver
announces the web's ":count rows added". On a failure, the footer shows the message and a **Try again**
button. Offline, it shows "Older entries need a connection." and **Try again**.

## R5. When it happened

**Decision**: the relative time ("2 hours ago", "il y a 2 heures") comes from
`RelativeDateTimeFormatter` in the app's locale, against an injected clock. The exact moment
(`date: .long, time: .shortened`) is part of the row's VoiceOver label, which stands in for the web's
`<x-timestamp>` tooltip. The email's "Sent :time" uses the same relative text in the web's sentence.
It reuses `relativeTime(_:now:locale:)` (`Monica/Offline/RelativeTime.swift`), which the "not up to date"
line already uses, so the app says time the same way everywhere.

**Rationale**: the web computes `diffForHumans` on the server. The app formats dates on the phone with
Foundation (Principle VI), so they follow the phone's language like the rest of the app.

## R6. The email copy as text

**Decision**: a pure function `EmailText.plain(fromHTML:) -> String` (`Monica/Data/Logs/EmailText.swift`):

1. It drops `<head>`, `<style>` and `<script>` elements with their content.
2. It turns `<br>`, and the end of `p`, `div`, `h1`–`h6`, `li`, `tr`, `table` and `blockquote`, into
   line breaks.
3. It removes every other tag.
4. It decodes entities: `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&#39;`, `&apos;`, `&nbsp;`, and decimal and
   hexadecimal numeric entities.
5. It collapses runs of spaces and keeps at most one empty line between paragraphs, then trims.

The screen shows the result in a `Text` that can be selected, with no link detection.

**Rationale**: the spec asks for readable text with nothing that runs or loads content (FR-006), and
Principle V forbids a web view. `NSAttributedString(data:options:[.documentType: .html])` was
rejected: it runs WebKit on the main thread, can fetch remote images, and its output is hard to test.
A small, pure function is fully unit tested on the instance's real email templates.

## R7. Navigation

**Decision**: `SettingsPage.logs` is added and the menu item gets its page. `VaultsRoute` shows
`LogsRoute` as it shows Profile and Preferences. Inside, the page's `NavigationStack` pushes typed
destinations `LogsDestination.email(EmailSent)` and `.allEmails`. The full list pushes `.email` too.
The bar keeps the `AccountButton` and the title "Logs" (header trait, focused when the page opens).

## R8. Rows and accessibility

- **Activity row**: a decorative symbol, the author (headline) and the action key (caption,
  monospaced, secondary) on one line that wraps, then the sentence, then the relative time · the
  address or "No address, so this was the application itself". It is one accessibility element:
  "Author, sentence, exact moment, address". The key is not read, because the sentence already says
  what happened (spec assumption). The `source` is not shown.
- **Email row**: a button, read as one element: "Subject, To: address, status, Sent <exact date>".
  The status is a bordered label with its **word** and a decorative symbol (checkmark for delivered,
  clock for on its way, warning sign for bounced, raised hand for marked as spam), both in the ink
  colour. The web's tones (green, orange, red) are left out: the system colours fall under 3:1 in
  light, and the word already carries the meaning. The status and the sending date stack when they do
  not fit side by side.
- **Missing values**: a null subject reads "No subject", and a null copy reads "This copy was not
  kept." (two new strings, en + fr; the web has neither case).
- The section titles carry the header trait, and their descriptions do not. ":count rows added", a
  failed page and the stale notice are announced.
- Every way to try again is a button as well as pull to refresh: under a section that failed, under
  the "not up to date" line, and at the end of the list. Still offline, Try again says so again.
- Coming back from an email keeps the pages added and does not move the focus; each screen focuses
  its title (Emails sent: its description, the title being in the system bar) only when it opens.

## R9. View models

**Decision**: three view models, one for each screen, all `@Observable @MainActor` with one `state`:

- `LogsViewModel`: Activity (copy, page 1, more, refresh) and the recent emails.
- `EmailsViewModel`: the full list, paged.
- `EmailViewModel`: one email (copy, then the instance).

The paging rules (append without repeats, completeness, footer state) are one pure value type,
`PagedList<Item: Identifiable>`, used by Activity and by the full email list. These are two real
consumers (Principle I).

## R10. Wording

Every web text reuses `lang/fr_FR.json`: Logs → "Historique" (the menu already says so), Activity →
"Activité", Emails sent → "E-mails envoyés", the statuses "Distribué", "En cours d'acheminement",
"Rejeté", "Signalé comme indésirable", "Sent :time" → "Envoyé :time", "To:" → "À :", the descriptions,
the empty states and "Browse all emails" → "Voir tous les e-mails". About 22 strings come from the
web. The app adds about 6: the loading footer, the offline footer, "No subject", "This copy was not
kept.", and the row's VoiceOver label formats.

## R11. The fake instance

`FakeMonica+Logs.swift` answers the three routes with entries for every case: a person, a person who
left (an address as author), the system (no address), an unknown action key, a long IPv6 address,
and 60 entries in all, so paging shows. The emails cover each of the four statuses, a null subject,
a null copy, and HTML with a table, entities and a removed link, and there are 7 in all, so Browse all
emails shows. A switch makes the next page fail.
