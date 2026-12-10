---
description: "Tasks for the account logs"
---

# Tasks: Account Logs

**Input**: Design documents from `specs/019-account-logs/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required by the constitution (Principle III). Every view model, repository, pure function
and non-UI type gets Swift Testing tests in `MonicaTests` against `FakeMonica`, written in the same
task as the code. There are no UI tests (Principle IV).

**Organization**: one phase per user story of spec.md. The foundational phase holds the work every
story reads: the types and their decoding, the paged list, the schema, the fake and the reading of
Activity. Each later story adds its own calls, state, events and part of the screen.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 activity, US2 emails sent, US3 offline

---

## Phase 1: Setup

- [X] T001 Create the folders `Monica/Logs/`, `Monica/Data/Logs/`, `MonicaTests/Logs/` and `MonicaTests/Data/Logs/`, then run `xcodegen generate`. XcodeGen picks up every file under `Monica/` and `MonicaTests/`, so `project.yml` does not change

---

## Phase 2: Foundational (blocks every story)

- [X] T002 [P] Add the types of data-model.md in `Monica/Data/Logs/LogEntry.swift`:
  - `LogEntry`, with data-model.md `LogEntry.id`, `.author`, `.action`, `.description`, `.ipAddress` (nullable) and `.createdAt` (seconds since 1970).
  - `EmailSent`, with data-model.md `EmailSent.id`, `.subject` (nullable), `.emailAddress`, `.status`, `.sentAt` (nullable) and `.body` (nullable, only from the show route).
  - `EmailDeliveryStatus`, with data-model.md `EmailDeliveryStatus`'s four raw values and an unknown value decoding as `.sent`. Each case gives its title key, SF Symbol and tone.
  - `KeptActivity` and `KeptEmails`.
  - The JSON:API decoding of contracts/monica-api.md, through `ApiPage` for the lists and a one-item document for `GET /emails-sent/{id}`.

  Tests go in `MonicaTests/Data/Logs/LogDecodingTests.swift`:
  - a full log row, and a system row with a null `ip_address`;
  - a row that cannot be read, which is dropped;
  - each of the four statuses, and an unknown one;
  - null `subject`, `sent_at` and `body`;
  - a list row without `body`.
- [X] T003 [P] Write `PagedList<Item: Identifiable & Equatable>` in `Monica/Data/Logs/PagedList.swift` (data-model.md `PagedList.items`, `.pagesLoaded`, `.total`, `.isComplete`; research R4). It has `replacingFirst(page:total:pageSize:)`, `appending(page:total:pageSize:)` (dropping any id already in `items`) and `nextPage` (nil when complete).

  Tests go in `MonicaTests/Data/Logs/PagedListTests.swift`:
  - the first page;
  - appending without repeats when rows shifted by one and by a whole page;
  - completeness from a short page and from reaching `total`;
  - an empty first page;
  - a refresh that replaces everything;
  - `nextPage` after each step.
- [X] T004 [P] Add `OfflineSchemaV7` with `CachedAccountPart` in `Monica/Data/Offline/OfflineSchemaV7.swift`. Its fields are data-model.md `CachedAccountPart.localID` (unique), `.serverID`, `.syncState`, `.serverUpdatedAt`, `.syncedAt`, `.part` (unique), `.content` and `.readAt`. The other models of V6 are unchanged. In `Monica/Data/Offline/OfflineSchema.swift`, set `typealias OfflineSchema = OfflineSchemaV7`, add `typealias CachedAccountPart = OfflineSchemaV7.CachedAccountPart`, and add V7 to `OfflineMigrationPlan.schemas` with `.lightweight(fromVersion: OfflineSchemaV6.self, toVersion: OfflineSchemaV7.self)`.

  Tests go in `MonicaTests/Data/Offline/OfflineMigrationTests.swift` (with the other migrations) and `OfflineCopyTests.swift` (erasure):
  - a V6 store with a kept profile opens as V7 and keeps the profile;
  - a `CachedAccountPart` is written and read back;
  - `OfflineCopy.erase()` removes it.
- [X] T005 Create `Monica/Debug/FakeMonica+Logs.swift`, answering the three routes of contracts/monica-api.md with the cases of research R11, and honouring `page` and `per_page`. Activity has 60 entries, newest first, among them:
  - a person;
  - a person who left (an address as author);
  - the system (`ip_address` null);
  - an unknown action key;
  - an IPv6 address.

  There are 7 emails, covering the four statuses, a null subject, a null body, and an HTML body with a table, entities and a `<br>`. Add to `Settings` a switch `failsNextLogsPage` (the next page past the first answers 500 once). `GET /emails-sent/{id}` answers 404 for an unknown id. Route it from `Monica/Debug/FakeMonica.swift`
- [X] T006 Create `AccountLogsRepository` (`@MainActor`, injected `SessionManager`, `OfflineCopy`, `now`) in `Monica/Data/Logs/AccountLogsRepository.swift`, with the reading of Activity:
  - `cachedActivity() -> Cached<KeptActivity>?`.
  - `activity(page:) async throws(ApiError) -> ApiPage<LogEntry>`, which calls `GET /api/v1/logs?page=&per_page=50`. Page 1 writes the `activity` part (data-model.md `CachedAccountPart.part`, `.content`, `.syncedAt`) and later pages are not kept (research R3).

  Tests go in `MonicaTests/Data/Logs/AccountLogsRepositoryTests.swift` against the fake:
  - page 1 is read and kept;
  - page 2 is read and not kept;
  - `cachedActivity` returns what was kept and its date;
  - nothing is kept without an open copy.
- [X] T007 [P] Add `SettingsPage.logs` and give the `logs` item `page: .logs` in `Monica/Account/SettingsItem.swift`. Update `MonicaTests/Account/SettingsItemTests.swift`: Logs is available, and the other unavailable items are unchanged

**Checkpoint**: entries and emails decode, the paged list is correct, the copy has its model, and Activity can be read and kept.

---

## Phase 3: User Story 1 - See what happened on my account (Priority: P1) 🎯 MVP

**Goal**: Logs opens from the menu and shows Activity, newest first, loading older entries as the
person scrolls, with pull to refresh and the empty state.

**Independent Test**: open the menu, tap Logs, compare the first entries with the web (or the fake),
then tap Load more to reach the 60th entry without seeing a repeat.

- [X] T008 [US1] Create `LogsUiState` in `Monica/Logs/LogsUiState.swift` with the activity part of data-model.md `LogsUiState`: `activity: Load<PagedList<LogEntry>>`, `footer: Footer` (`idle`, `loading`, `failed(message)`, `offline`, `end`), `stale`, `isRefreshing` and `now`. Add the derived values the screen draws:
  - the relative time through `relativeTime(_:now:locale:)` (research R5);
  - the address line, or the web's sentence when there is none;
  - `rowLabel(for:)`, read as author, sentence, exact moment (`date: .long, time: .shortened`) and address, without the action key (contracts/ui.md "Accessibility");
  - `showsActivityEmpty`.

  Tests go in `MonicaTests/Logs/LogsUiStateTests.swift`:
  - each footer state;
  - the label of a person row and of a system row;
  - the relative time with a fixed `now`;
  - the empty state.
- [X] T009 [US1] Create `LogsViewModel` (`@MainActor @Observable`, injected `AccountLogsRepository` and `now: () -> Date`) in `Monica/Logs/LogsViewModel.swift`, with the activity transitions of data-model.md "Transitions":
  - it starts from `cachedActivity()`;
  - `load()` reads page 1;
  - `loadMore()` reads `nextPage`, at most one request at a time, and ignores the call when the list is complete;
  - `retryMore()` asks for the same page again;
  - `refresh()` replaces the list from page 1.

  A failed request keeps what is shown and sets the footer or `failed(message)`. An ended session or a cancelled task changes nothing (the same `catch` as `PreferencesViewModel.load()`).

  Tests go in `MonicaTests/Logs/LogsViewModelTests.swift` against the fake:
  - loading, then ready;
  - scrolling to 60 entries with no repeat, then the footer `end`;
  - a new entry inserted on the fake between two pages leaves no repeat;
  - a failed next page (`failsNextLogsPage`), then a retry that loads it;
  - refresh resets to page 1;
  - an empty account;
  - a failure with nothing kept;
  - a second `loadMore()` while one is running is ignored.
- [X] T010 [P] [US1] Create the stateless `LogRowView` in `Monica/Logs/LogRowView.swift`, following contracts/ui.md "Logs page" 3 and research R8:
  - a decorative symbol;
  - the author (headline) and the action key (caption, monospaced, secondary, hidden from VoiceOver) in a wrapping layout;
  - the sentence;
  - the relative time · the address (monospaced, wrapping anywhere).

  The row is one accessibility element labelled with `rowLabel(for:)`
- [X] T011 [US1] Create `LogsRoute` and the stateless `LogsScreen` in `Monica/Logs/LogsScreen.swift`, following contracts/ui.md:
  - the `AccountButton` bar titled "Logs", focused for VoiceOver on appear as on Preferences;
  - `StaleNoticeView`;
  - the Activity card (`ProfileCardView`) with its title (header trait), description, rows, the footer (Load more calls `loadMore()`, as on the web; Load more and Try again are at least 44 pt; ":count rows added" is announced) and the empty state;
  - the loading and failure states as on Preferences;
  - `.refreshable` calling `refresh()`;
  - announcements of the footer states.

  Leave a `LogsDestination` enum and a `NavigationStack` path ready for US2
- [X] T012 [US1] Show the page from the menu. In `Monica/Vaults/VaultsRoute.swift`, `case .logs` shows `LogsRoute(viewModel: makeLogs(), account: account.state.badge, onAccount: { account.openMenu() })`. Add a `makeLogs` closure to `VaultsRoute` and `Monica/RootView.swift`, built in `Monica/MonicaApp.swift` from one `AccountLogsRepository` shared for the session (FR-001)
- [X] T013 [US1] Add the strings of this story to `Monica/Resources/Localizable.xcstrings` in English and French, from the web's `lang/fr_FR.json` (research R10): "Activity", its description, "Nothing has happened yet" and its explanation, "No address, so this was the application itself", the footer's "Loading…", and the row label format. The page title reuses `settings_logs`. Run `LocalizationParityTests`
- [X] T014 [P] [US1] Add previews in `Monica/Logs/LogsScreen+Previews.swift`, in light and dark, from sample states: loading, failed, ready with each kind of row, loading more, more failed, empty, and the largest accessibility size in French

**Checkpoint**: Logs opens from the menu and Activity reads, pages and refreshes correctly (the MVP).

---

## Phase 4: User Story 2 - Check the emails Monica sent me (Priority: P2)

**Goal**: the Emails sent section with the five most recent emails, Browse all emails, and one email
opened as readable text.

**Independent Test**: on the fake, see five emails with their four statuses as words, open the one
with the HTML table and read clean text, then open Browse all emails and see the 7.

- [X] T015 [P] [US2] Write `EmailText.plain(fromHTML:)` in `Monica/Data/Logs/EmailText.swift` (research R6). It drops `head`, `style` and `script`, turns `br` and the ends of block elements into line breaks, removes the other tags, decodes the named and numeric entities, collapses whitespace, keeps at most one empty line, and trims.

  Tests go in `MonicaTests/Data/Logs/EmailTextTests.swift`:
  - paragraphs and `<br>`;
  - a table;
  - a list;
  - `&amp;`, `&nbsp;`, `&#39;`, `&#x2014;`;
  - an unknown entity kept as is;
  - a `<style>` block dropped;
  - nested tags;
  - an empty string;
  - a real Monica email template (the sign-in link email after HTML Purifier).
- [X] T016 [US2] Extend `AccountLogsRepository` with the emails:
  - `cachedRecentEmails()` and `recentEmails()`, which call `GET /emails-sent?per_page=5` and write the `emails` part;
  - `emails(page:)` (`per_page=25`, not kept);
  - `cachedEmail(id:)`, which updates `readAt`;
  - `email(id:)`, which writes `email:<id>` with `serverID` set (data-model.md `CachedAccountPart.serverID`). It keeps at most 20 such parts and deletes the one with the oldest `readAt` (data-model.md `CachedAccountPart.readAt`; research R3). A 404 deletes the kept part of that email.

  Tests go in `AccountLogsRepositoryTests.swift`:
  - the recent emails are kept with their total;
  - a later page is not kept;
  - an opened email is kept with its body;
  - the 21st opened email removes the least recently read;
  - reading a kept email moves it up;
  - a 404 removes it.
- [X] T017 [US2] Add the emails to `LogsUiState` (`emails: Load<KeptEmails>`, `showsBrowseAllEmails` when `total > 5`, `showsEmailsEmpty`, the email row label "Subject, To: address, Status, Sent …", "No subject" for a null subject) and to `LogsViewModel`:
  - it starts from `cachedRecentEmails()`;
  - `load()` and `refresh()` read the recent emails alongside page 1 with `async let`;
  - a failure of one section does not hide the other.

  Tests go in `LogsUiStateTests.swift` and `LogsViewModelTests.swift`:
  - five emails and Browse all shown with 7;
  - no Browse all with 5 or fewer;
  - the empty state;
  - the label with and without a subject or `sentAt`;
  - the emails failing while Activity loads.
- [X] T018 [US2] Create `EmailsUiState` (data-model.md `EmailsUiState`) in `Monica/Logs/LogsUiState.swift` and `EmailsViewModel` in `Monica/Logs/EmailsViewModel.swift`. It is paged through `PagedList` with the same `load`, `loadMore`, `retryMore` and `refresh` as Activity. Tests go in `MonicaTests/Logs/EmailsViewModelTests.swift`: the 7 emails over pages of 25 (and of 3, with a page size given to the fake to prove paging), the footer `end`, a failure, then a retry
- [X] T019 [US2] Create `EmailUiState` (data-model.md `EmailUiState`, with `copy`: `loading`, `ready(text)`, `notKept`, `failed(message)`) in `Monica/Logs/LogsUiState.swift` and `EmailViewModel` in `Monica/Logs/EmailViewModel.swift`. It starts from the row it was opened with and from `cachedEmail(id:)`, then calls `email(id:)`, and turns the body into text with `EmailText.plain(fromHTML:)`. A null body gives `notKept`.

  Tests go in `MonicaTests/Logs/EmailViewModelTests.swift`:
  - loading, then ready text;
  - a null body;
  - a 404 message;
  - a failure with nothing kept, then a retry.
- [X] T020 [P] [US2] Create the stateless `EmailRowView` and `EmailStatusView` in `Monica/Logs/EmailRowView.swift` (research R8). The row is a button with a chevron, read as one element with its label. The status capsule shows its symbol (decorative) and its word, with the tone colour checked at 4.5:1 in light and dark
- [X] T021 [US2] Add the Emails sent card to `LogsScreen` in `Monica/Logs/LogsScreen.swift`: its title (header trait), description, up to five `EmailRowView`, **Browse all emails** when `showsBrowseAllEmails`, and the empty state. Push `LogsDestination.email(EmailSent)` and `.allEmails` on the page's `NavigationStack` (research R7)
- [X] T022 [P] [US2] Create the stateless `EmailsScreen` in `Monica/Logs/EmailsScreen.swift` (contracts/ui.md "Emails sent"): an inline title, the description, rows, the footer and `.refreshable`. Each row pushes `.email`
- [X] T023 [P] [US2] Create the stateless `EmailScreen` in `Monica/Logs/EmailScreen.swift` (contracts/ui.md "One email"):
  - the subject as title;
  - "To:", the status and "Sent :time" with the exact date in the label;
  - the note about removed links;
  - the copy in a selectable `Text` with no data detectors, or the not-kept line, the loading state or the error with Try again;
  - the title focused for VoiceOver on appear.
- [X] T024 [US2] Wire the destinations: `LogsRoute` builds `EmailsViewModel` and `EmailViewModel` through `makeEmails` and `makeEmail(EmailSent)` closures passed from `Monica/Vaults/VaultsRoute.swift`, `Monica/RootView.swift` and `Monica/MonicaApp.swift`, sharing the session's `AccountLogsRepository`
- [X] T025 [US2] Add the strings of this story in English and French, from the web (research R10): "Emails sent" and its two descriptions, "No email has been sent yet" and its explanation, "Browse all emails", "Delivered", "On its way", "Bounced", "Marked as spam", "Sent %@", "To:", and "We remove the links from this copy, since they have probably expired.". Add the app's new strings: "No subject", "This copy was not kept." and the email row label format
- [X] T026 [P] [US2] Add previews in `Monica/Logs/LogsScreen+Previews.swift`, in light and dark: the page with emails, with Browse all and with no email, `EmailsScreen` ready and with its footer states, and `EmailScreen` ready, not kept, loading, failed, and a long copy at the largest size

**Checkpoint**: the whole web page can be read on the phone.

---

## Phase 5: User Story 3 - Read my logs offline (Priority: P3)

**Goal**: without a connection, the screens show the copy at once with "Not up to date. Last
updated…", and say when a connection is needed.

**Independent Test**: open Logs and one email online, cut the connection, then reopen. See the copy
and the notice, the offline footer at the end of Activity, the email that was opened, and the
connection error on an email that was never opened.

- [X] T027 [US3] In `LogsViewModel`, show the kept Activity and emails at once, with `stale` set from the copy's `syncedAt` when the instance cannot be reached and cleared when it answers. Set the footer to `offline` when the next page fails for want of a connection. `retryMore()` tries again.

  Tests go in `MonicaTests/Logs/LogsViewModelOfflineTests.swift`:
  - the copy shown before any answer;
  - "not up to date" with its date when the fake is unreachable;
  - the notice cleared after a successful refresh;
  - the offline footer, and a retry once the fake is reachable again;
  - nothing kept and offline gives the connection error;
  - after `SessionManager` ends the session, `cachedActivity()` and `cachedRecentEmails()` are nil.
- [X] T028 [US3] Apply the same offline behaviour to `EmailsViewModel` (the kept recent emails shown first, then the offline footer) and to `EmailViewModel` (a kept copy shown with the stale notice, and no copy offline gives the connection error with Try again). Tests are added to `EmailsViewModelTests.swift` and `EmailViewModelTests.swift`
- [X] T029 [US3] Show `StaleNoticeView` on `EmailsScreen` and `EmailScreen`, and show the offline footer line on `LogsScreen` and `EmailsScreen`. Add "Older entries need a connection." in English and French, plus the offline previews of the three screens in `Monica/Logs/LogsScreen+Previews.swift`

**Checkpoint**: every story works and the page meets Principle VIII.

---

## Phase 6: Polish & cross-cutting

- [X] T030 [P] Update `docs/FEATURES.md` with the Logs page (the `feature-documentator` skill)
- [X] T031 [P] Run the `accessibility-reviewer` agent on the change and fix its findings. Then run the Accessibility Inspector audit on the three screens in light and dark, check them with VoiceOver, and check the largest accessibility text size (contracts/ui.md "Accessibility")
- [X] T032 Run the definition of done: `xcodegen generate && swiftformat . && swiftlint --strict`, the `MonicaTests` run with its result bundle, and `scripts/check-coverage.sh` (at least 80%)
- [ ] T033 Check by hand on the simulator following quickstart.md, on the fake and on `monica.test`, in English and French. Reinstall and relaunch the app on the simulator, and take screenshots for the pull request (the `take-screenshot` skill)

---

## Dependencies & Execution Order

- **Setup (T001)** → **Foundational (T002–T007)**. T002, T003, T004 and T007 can run in parallel. T005 needs T002. T006 needs T002, T004 and T005.
- **US1 (T008–T014)** needs the foundational phase. It is the MVP.
- **US2 (T015–T026)** needs the foundational phase and `LogsScreen`/`LogsViewModel` from US1 (T009, T011). T015, T020, T022 and T023 can start as soon as their inputs exist.
- **US3 (T027–T029)** needs US1 for Activity and US2 for the email screens. T027 can follow US1 alone.
- **Polish (T030–T033)** comes after the stories delivered.

## Parallel examples

- Foundational: T002 (types), T003 (`PagedList`), T004 (schema V7) and T007 (menu item) together.
- US1: T010 (`LogRowView`) and T014 (previews), once T008 exists.
- US2: T015 (`EmailText`), T020 (`EmailRowView`), T022 (`EmailsScreen`) and T023 (`EmailScreen`) together, once their view models exist.

## Implementation strategy

1. **MVP**: Setup, then Foundational, then US1. Logs opens, and Activity reads and pages. Validate it
   with the US1 independent test and stop if needed.
2. **Increment**: US2 adds the emails. Validate it with its independent test.
3. **Increment**: US3 adds offline reading. Validate it in airplane mode.
4. Polish, the definition of done, then a pull request (the `pull-requests` skill).
