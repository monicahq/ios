---
description: "Task list for A contact's page"
---

# Tasks: A contact's page

**Input**: Design documents from `specs/009-contact-view/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required. Constitution Principle III says every view model, repository and non-UI type is
unit tested in the same change (Swift Testing, fakes, no real delays). Principle IV rules out UI
tests. Test tasks come before the code they cover.

**Organization**: Grouped by user story (spec.md: US1 P1, US2 P1, US3 P2, US5 P2, US4 P3; US6, the
inactive chrome, is folded into the stories that draw each control). Phases follow priority.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: the user story it serves (US1 to US5)

---

## Phase 1: Setup

**Purpose**: folders, strings and the one new colour every phase uses

- [X] T001 Create the folders `Monica/ContactPage/`, `Monica/Data/ContactPage/`, `MonicaTests/ContactPage/` and `MonicaTests/Data/ContactPage/`, and run `xcodegen generate`
- [X] T002 Add every key of research.md R11 to `Monica/Resources/Localizable.xcstrings` in English and French, copying the web's English and `../monica/lang/fr_FR.json` French where the web has the text and Android's English (`../android/app/src/main/res/values/strings.xml`) where Android has it. Plural variations in both languages for ":count awaiting an answer", ":count year old", the tab count label ("%lld entries on this page"), "%lld entries" (timeline years) and the repeat phrases with an interval ("Every %lld months"...)
- [X] T003 [P] Add `Monica/Resources/Assets.xcassets/Colors/Action.colorset` (light and dark) per research.md R10: a blue reaching 4.5:1 on `GroupedCard` and `GroupedPage` in both appearances, measured with the check of `docs/accessibility.md`; record the measured ratios in the commit message

**Checkpoint**: the project builds with the new folders, keys and colour

---

## Phase 2: Foundational (data layer, copy, fake instance, navigation types)

**Purpose**: every part of the page can be asked, decoded, kept and read back; the page can be pushed

**⚠️ CRITICAL**: no story can start before this phase is done

### Tests first

- [X] T004 [P] Write `MonicaTests/Data/ContactPage/ContactPageDecodingTests.swift`: decode each answer of contracts/monica-api.md (requests 1 to 8) from JSON samples taken from `../monica` docs at `origin/main`, into data-model.md `ContactSummary`, `ContactPages`, `ContactReminders`, `ContactRelationships`, `ContactGroups`, `ContactTimeline`. Cover: missing optional attributes; an unknown field `type` kept as its text (data-model.md `TemplateField.type`); `rows[].id` as an integer read as a string (`FieldRow.id`); `input.value` kept only for `phone` and `email` (`TemplateField.rawValue`); `is_hidden` with null value; reminder dates filtered to waiting ones (research.md R2; `ReminderDate.category`); the reminder's `cadence`/`interval` joined by id (`ReminderDate.repeat`); `system_behavior` joined into `Relation.behaviour`; the other side and `contactHoldsRoleA` from `contact_a`/`contact_b` (`Relation.other`); the contact left out of `TimelineEvent.others`
- [X] T005 [P] Write `MonicaTests/Data/ContactPage/ContactPageRepositoryTests.swift` against `FakeMonica` and a temporary store: each part asks its paths and queries (contracts/monica-api.md), relationships and relationship types follow every page until `meta.total`; a two-request part fails when either fails; each answer replaces its `CachedContactPart` (one per vault, contact and part) and `cachedPart` reads it back with its date; `serverUpdatedAt` set from the contact's `updated_at` for the `contact` part only (data-model.md `CachedContactPart.serverUpdatedAt`); an undecodable `content` reads as nil; `forget(vaultID:contactID:)` removes only that contact's parts; 404, 422, network and 503 map to `ApiError` as `ContactRepository` does
- [X] T006 [P] Add to `MonicaTests/Data/Offline/OfflineMigrationTests.swift`: a store written with `OfflineSchemaV4` opens with `OfflineSchemaV5`, keeping its vaults, dashboard sections and contacts
- [X] T007 [P] Add to `MonicaTests/Data/Contacts/ContactRepositoryTests.swift`: `forget(vaultID:)` also removes that vault's `CachedContactPart` records and keeps other vaults'
- [X] T008 [P] Add to `MonicaTests/Vaults/VaultDestinationTests.swift`: pushing a `ContactDestination` on a path holding a vault, on its search, and on another contact; the back-to-tab function (research.md R7) returning the path cut back to the vault with its `tab` set to `.dashboard` or `.people`, from one and from several stacked contacts

### Implementation

- [X] T009 [P] Create `Monica/Data/ContactPage/ContactPage.swift` with `ContactPart` and the value types of data-model.md "Parts" (`ContactSummary`, `ContactPages` / `TemplatePage` / `TemplateSection` / `TemplateField` / `FieldRow`, `ContactReminders` / `ReminderDate` / `ReminderFilter`, `ContactRelationships` / `Relation` / `Related`, `ContactGroups` / `Membership`, `ContactTimeline` / `TimelineEvent`), all `Hashable, Codable, Sendable`; `TemplateField.type` is a `String` (data-model.md `TemplateField.type`), reuse `Day` and `DatePrecision` from `Monica/Data/Dashboard/Dashboard.swift`
- [X] T010 [P] Create `Monica/Data/ContactPage/ContactPageResource.swift`: `Decodable` resources for requests 1 to 8 of contracts/monica-api.md, lenient as `ContactResource`, and their mapping into the T009 types (research.md R2, R3, R4). Extend `ReminderDateResource` in `Monica/Data/Dashboard/Dashboard.swift` with optional `answer` and `cancelled_reason` instead of a second resource
- [X] T011 Add `OfflineSchemaV5` with `CachedContactPart` (data-model.md "Offline record": the five sync fields, `vaultID`, `contactID`, `part`, `content`) to `Monica/Data/Offline/OfflineSchema.swift`, point `OfflineSchema` at it, add the typealias and a `.lightweight` stage V4 → V5 to `OfflineMigrationPlan`
- [X] T012 Create `Monica/Data/ContactPage/ContactPageRepository.swift` (`@MainActor final class`, `SessionManager`, `OfflineCopy`, `now` injected, as `DashboardRepository`): `instanceBase`; `part(_ part: ContactPart, vaultID:contactID:) async throws(ApiError) -> ContactPartContent` (an enum with one case per part) running a part's requests together (`async let`) and keeping the answer; `cachedPart(_:vaultID:contactID:) -> Cached<ContactPartContent>?`; `forget(vaultID:contactID:)`. Percent-encode ids as `ContactRepository` does. Depends on T009–T011
- [X] T013 In `Monica/Data/Contacts/ContactRepository.swift`, make `forget(vaultID:)` also delete the vault's `CachedContactPart` records (research.md R6)
- [X] T014 [P] Create `Monica/Debug/FakeMonica+ContactPage.swift`: routes 1 to 8 for the fake's contacts, with Chandler Bing (favourite, age, two pages, a repeater of two phones, an email, an address, a hidden sensitive field, one overdue monthly reminder and three upcoming, parents with one partial, children, a current partner, an ended relationship, three groups with one left, six life events over three years, `meta.total` above 5) and Ross Geller (one page "Work", nothing else), more than 100 relationships for one fake contact to test paging, a setting to answer 404 on groups and to fail one route
- [X] T015 Add `ContactDestination` (`vaultID`, `contactID`) and `VaultsDestination.contact` to `Monica/Vaults/VaultRoute.swift`, with the pure back-to-tab path function of research.md R7, and make `VaultRoute` follow a change of its `tab` input (`.onChange`)
- [X] T016 Build `ContactPageRepository` in `Monica/MonicaApp.swift` and pass it to `RootView`

**Checkpoint**: T004–T008 pass; the fake instance answers every contact route

---

## Phase 3: User Story 1 - Open a contact and see who they are (Priority: P1) 🎯 MVP

**Goal**: People and Search rows open the page: top bar, face with star, name, subtitle, badges, facts,
the vault's tab bar; not found and errors.

**Independent Test**: tap Chandler in People: his face with the star, "Chandler Bing", "58 years
old · Basic contact", facts Last in touch, Reminders, Template; Back returns to People unchanged.

### Tests for User Story 1

- [X] T017 [P] [US1] Write `MonicaTests/ContactPage/ContactPageTextTests.swift` (subtitle part): data-model.md `ContactSummary.age` with and without `templateName`, the age phrase in English and French, plural forms
- [X] T018 [P] [US1] Write `MonicaTests/ContactPage/ContactUiStateTests.swift` (header part): `facts` (Last in touch relative and "never"; Reminders shown only once `reminders` is loaded, "none waiting" or the awaiting count from data-model.md `ContactReminders.awaitingCount`; Template), `face` with a photo address only when `contact` is the instance's answer, `staleSince` the oldest part from the copy
- [X] T019 [US1] Write `MonicaTests/ContactPage/ContactViewModelTests.swift` with a harness in `MonicaTests/ContactPage/Harness+ContactPage.swift` (fake instance, temporary copy, fixed clock), covering for the `contact` part: loading without copy; the copy at once then the answer; offline with a copy (`staleSince` its date, kept stale until an answer) and without (`failed`); 404 → `notFound` and the contact's parts forgotten, other parts' 404 ignored; 422 → `failed(.unexpectedAnswer)`; session ended leaves the state; `tryAgain`; `loadAvatars` fills the header photo; all six parts started together

### Implementation for User Story 1

- [X] T020 [P] [US1] Create `Monica/ContactPage/ContactPageText.swift` with the subtitle (data-model.md `ContactSummary.age`, `ContactSummary.templateName`) as a pure function returning localized text
- [X] T021 [US1] Create `Monica/ContactPage/ContactUiState.swift`: generic `PartState<Value>` (data-model.md "Screen state"), `ContactTab`, `ContactUiState` with `contact`, one typed state per other part, `tab`, `reminderFilter`, `photoBase`, `avatars`, `notice`, and the derived `facts`, `face`, `staleSince`, `faceAddresses`
- [X] T022 [US1] Create `Monica/ContactPage/ContactViewModel.swift` (`@MainActor @Observable`, `vaultID`, `contactID`, `ContactPageRepository`, `AvatarRepository`): `load()` starting all six parts in a task group as `DashboardViewModel.loadSection`, each showing its copy at once then the answer, the error rules of contracts/monica-api.md "Answers", forgetting on 404 after every part answered; `tryAgain()`; `retry(_ part:)`; `loadAvatars()`
- [X] T023 [P] [US1] Create `Monica/ContactPage/ContactHeaderView.swift`: floating top bar (back, Edit and More options disabled, using `floatingCircle`/`floatingCapsule`/`FloatingButtonStyle`), `FaceView` 104 pt with the star badge, name as header, subtitle, badges You / Partial contact / Archived, as contracts/ui.md; accessibility of contracts/ui.md "Accessibility" (face and star one element)
- [X] T024 [P] [US1] Create `Monica/ContactPage/ContactFactsView.swift`: the facts card, label above value, one element per row
- [X] T025 [US1] Create `Monica/ContactPage/ContactScreen.swift`: `ContactRoute` (owns the view model, `.task { load }`, `.task(id: faceAddresses) { loadAvatars }`, hides the system navigation bar, escape pops) and the stateless `ContactScreen` drawing the contact states of contracts/ui.md "States" (loading, failed with Try again, not found with Go back, loaded with header, `StaleNoticeView`, facts), with `VaultTabBarView(selection: .people)` as bottom inset whose selections call `onTab`
- [X] T026 [US1] In `Monica/People/PeopleRowView.swift` and `Monica/People/PeopleScreen.swift`, make each row a button calling `onOpen(row.id)` (one VoiceOver element, button trait, hint "Opens their page"); in `Monica/Search/SearchRowView.swift` and `Monica/Search/SearchScreen.swift`, `onOpen(vaultID, contactID)` with the result's own vault
- [X] T027 [US1] In `Monica/Vaults/VaultsScreen.swift` and `Monica/RootView.swift`: `makeContact(vaultID, contactID)`; the `.contact` destination showing `ContactRoute`; People and Search pushing it; the page's tab bar applying the back-to-tab path of T015; Back popping
- [X] T028 [P] [US1] Create `Monica/ContactPage/ContactScreen+Previews.swift` with loading, loaded (favourite, Me, partial, archived, no age), stale, failed and not found, in light, dark, `.accessibility5` and French

**Checkpoint**: US1 works alone: rows open the page, the header and facts show, Back and the tab bar work

---

## Phase 4: User Story 2 - Read the Overview (Priority: P1)

**Goal**: pill tabs with Overview selected; Reminders with its four filters, Immediate family, Groups,
Timeline, each with its own state; their actions drawn disabled.

**Independent Test**: Chandler's Overview shows the four blocks; Overdue leaves the overdue reminder;
tapping Helena opens her page; on an instance without groups the block is absent.

### Tests for User Story 2

- [X] T029 [P] [US2] Write `MonicaTests/Data/ContactPage/ImmediateFamilyTests.swift`: parents (`genealogy_parentage`, contact as `contact_b`), children (contact as `contact_a`), current partners (`romantic` and current only), ended partners left out, other types left out, the instance's order kept, a partial person kept (data-model.md `Related.isPartial`), all empty (research.md R4)
- [X] T030 [P] [US2] Add to `MonicaTests/ContactPage/ContactPageTextTests.swift`: the repeat phrase for each data-model.md `ReminderDate.repeat` cadence with interval 1 and more, in English and French; the reminder date line with its relative day; membership dates ("Since", "… to …", "Until", none) from data-model.md `Membership.joinedOn`/`leftOn`; timeline `byYear` with counts, newest first, events without a day last, and `hasMore` from data-model.md `ContactTimeline.total`
- [X] T031 [US2] Add to `MonicaTests/ContactPage/ContactUiStateTests.swift` and `ContactViewModelTests.swift`: `dates(in:)` for each `ReminderFilter`, `selectReminderFilter(_:)`, the empty line per filter; each Overview part loading, loaded, stale and failed on its own without changing the others; `retry(.groups)`; 404 on groups → `unavailable`; `openRelated` only for a non-partial person
- [X] T032 [US2] Add to `MonicaTests/ContactPage/ContactUiStateTests.swift`: `tabs` with Overview first and selected by default

### Implementation for User Story 2

- [X] T033 [P] [US2] Create `Monica/Data/ContactPage/ImmediateFamily.swift`: `immediateFamily(of:relationships:)` per research.md R4, and expose it on `ContactRelationships` (data-model.md `ContactRelationships`)
- [X] T034 [P] [US2] Add the repeat phrase, reminder date line, membership dates and timeline years to `Monica/ContactPage/ContactPageText.swift`, dates written with `Date.FormatStyle` in the person's locale
- [X] T035 [US2] In `Monica/ContactPage/ContactUiState.swift` and `ContactViewModel.swift`: `tabs` (Overview only until US3), `select(tab:)`, `selectReminderFilter(_:)`, the derived reminder rows per filter
- [X] T036 [P] [US2] Create `Monica/ContactPage/ContactTabsView.swift`: pill tabs in a horizontal `ScrollView` with `ScrollViewReader` keeping the selected one visible, selected filled `Color.ink`; tab bar container trait, `.isSelected`, labels with counts (contracts/ui.md "Accessibility")
- [X] T037 [US2] Create `Monica/ContactPage/ContactOverviewView.swift`: the four blocks of contracts/ui.md with headings and disabled actions (Add, Add life event, See the whole timeline, I remembered / I forgot) in `Color.action` / `groupedMuted`, the segmented filter, "Overdue" as a pill with the word, family captions and rows (chevron and `onOpenRelated` only for a record), groups with "Left", timeline years and rows with "With …" in `Color.action`; each block's loading, failed with Try again, empty line; Groups absent when `unavailable`; accessibility-size layout (actions under headings, rows stacked)
- [X] T038 [US2] Wire tabs and Overview into `Monica/ContactPage/ContactScreen.swift`, and `onOpenRelated` to push another `ContactDestination` in `Monica/Vaults/VaultsScreen.swift`
- [X] T039 [P] [US2] Add previews of Overview (full, every block empty, a block failed, groups unavailable, Overdue filter) to `Monica/ContactPage/ContactScreen+Previews.swift`, in light, dark, `.accessibility5` and French

**Checkpoint**: US1 and US2 work: the MVP (the page and its Overview)

---

## Phase 5: User Story 3 - Read the template's pages (Priority: P2)

**Goal**: one tab per page of the contact's template version with its count, each drawing its sections
and fields as the instance writes them; the Relationships tab.

**Independent Test**: Chandler shows Overview, General, Ways to connect, Relationships with counts;
Ross shows Overview, Work, Relationships; a hidden field reads "Hidden"; an unknown type still shows.

### Tests for User Story 3

- [X] T040 [P] [US3] Write `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: data-model.md `TemplateField.isFilled` (value, file, rows, none), `TemplateField.shown` (hidden, not recorded, text with line breaks, file name, rows), `TemplatePage.count` (nil when 0, rows counted once), `TemplateField.link` (phone → `tel:`, email → `mailto:`, url only `http`/`https`, percent-encoding, none for a hidden field or without `rawValue`), an unknown type shown as text
- [X] T041 [US3] Add to `MonicaTests/ContactPage/ContactUiStateTests.swift` and `ContactViewModelTests.swift`: `tabs` = Overview, the pages in order with counts, Relationships with `ContactRelationships.total` (count nil at 0 or not loaded); a selected page missing from a new `pages` answer falls back to Overview; `pages` loading or failed while Overview still shows; `byType` grouping with current first and "Ended"

### Implementation for User Story 3

- [X] T042 [P] [US3] Create `Monica/Data/ContactPage/ContactPages+Derived.swift` with the derived values of T040 (research.md R3, R5)
- [X] T043 [US3] Extend `tabs` and the selection fallback in `Monica/ContactPage/ContactUiState.swift`, and `byType` on `ContactRelationships` in `Monica/Data/ContactPage/ImmediateFamily.swift`
- [X] T044 [P] [US3] Create `Monica/ContactPage/TemplatePageView.swift`: sections as cards with header titles, field rows label above value, links as `Link` in `Color.action`, "Not recorded", "Hidden" with `eye.slash`, repeater rows, the web's empty-page line with the contact's first name; one element per field row
- [X] T045 [P] [US3] Create `Monica/ContactPage/RelationshipsView.swift`: per type caption, rows with initials face, name, role, "Ended", chevron and `onOpenRelated` for a record; the empty line
- [X] T046 [US3] Switch the content under the tabs in `Monica/ContactPage/ContactScreen.swift` between Overview, a template page and Relationships, each with its part's loading and failed states
- [X] T047 [P] [US3] Add previews of a template page (every field state, a repeater, an empty page), Ross's single page and the Relationships tab to `Monica/ContactPage/ContactScreen+Previews.swift`, in light, dark, `.accessibility5` and French

**Checkpoint**: every tab of every template renders

---

## Phase 6: User Story 5 - Read a contact offline (Priority: P2)

**Goal**: every part shows from the copy at once and stays readable offline, with the "not up to date"
line; parts never loaded say so alone; nothing outlives the session.

**Independent Test**: open Chandler and his tabs online, go offline, relaunch, open him: everything
shows with "Not up to date. Last updated…".

### Tests for User Story 5

- [X] T048 [US5] Add to `MonicaTests/ContactPage/ContactViewModelTests.swift` a journey: load online, then a new view model offline over the same copy shows every part with `staleSince` the oldest copy date; a part never kept shows `failed` alone; back online the answer replaces each part and `staleSince` is nil
- [X] T049 [P] [US5] Add to `MonicaTests/Auth/SessionManagerOfflineTests.swift` (the suite checking that a session's end erases the copy) a case proving `CachedContactPart` records are gone after each way a session ends
- [X] T050 [P] [US5] Add to `MonicaTests/Data/ContactPage/ContactPageRepositoryTests.swift`: no photo address in any kept `content` (data-model.md `CachedContactPart.content`), and `syncState` stays `.synced`

### Implementation for User Story 5

- [X] T051 [US5] Fix whatever T048–T050 reveal in `Monica/ContactPage/ContactViewModel.swift` and `Monica/Data/ContactPage/ContactPageRepository.swift`, and make sure `StaleNoticeView(since: state.staleSince)` shows under the header in `Monica/ContactPage/ContactScreen.swift` for every tab

**Checkpoint**: Principle VIII met for the page

---

## Phase 7: User Story 4 - Reach the contact in one tap (Priority: P3)

**Goal**: call, message and mail from the first phone and email the template holds; event drawn
disabled; a message when no app can do it.

**Independent Test**: Chandler: call asks to call his first number; Ross: only "event", dimmed.

### Tests for User Story 4

- [X] T052 [P] [US4] Add to `MonicaTests/Data/ContactPage/ContactPagesTests.swift`: `ContactPages.reachableBy` (data-model.md `ContactPages.reachableBy`) takes the first non-hidden phone and email in order, inside repeater rows too, and nothing when none
- [X] T053 [US4] Add to `MonicaTests/ContactPage/ContactUiStateTests.swift` and `ContactViewModelTests.swift`: `quickActions` (call and message with a phone, mail with an email, event always and inactive, none of the three before `pages` loads); `noAppFor(_:)` sets the one-time `notice` and `dismissNotice()` clears it

### Implementation for User Story 4

- [X] T054 [US4] Add `reachableBy`, `QuickAction` and their URLs to `Monica/Data/ContactPage/ContactPages+Derived.swift` and `quickActions`, `notice`, `noAppFor(_:)`, `dismissNotice()` to `Monica/ContactPage/ContactUiState.swift` / `ContactViewModel.swift` (research.md R5)
- [X] T055 [US4] Draw the quick-action tiles in `Monica/ContactPage/ContactHeaderView.swift` (wrapping two by two at accessibility sizes, event disabled), opening each URL with the `openURL` environment action and calling `onNoApp` when it is not accepted; show and announce `notice` in `Monica/ContactPage/ContactScreen.swift`
- [X] T056 [P] [US4] Add previews of the quick actions (all, phone only, none, the notice) to `Monica/ContactPage/ContactScreen+Previews.swift`

**Checkpoint**: every story works

---

## Phase 8: Polish & cross-cutting

- [X] T057 [P] Update `docs/architecture.md`: `ContactPageRepository` and `CachedContactPart` (schema V5) in "Offline copy", the contact destination and its tab bar in "The signed-in app", the `Action` colour in "Theme"
- [X] T058 [P] Add the feature to `docs/FEATURES.md` with the `feature-documentator` skill
- [X] T059 Run the `accessibility-reviewer` agent on the change and fix what it reports in `Monica/ContactPage/`, `Monica/People/`, `Monica/Search/` and `Monica/Vaults/`
- [X] T060 Run the `definition-of-done` checks: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests with the result bundle, `scripts/check-coverage.sh build/unit-tests.xcresult` (≥ 80%), and `LocalizationParityTests` green
- [ ] T061 Check by hand on the iPhone 17 simulator (iOS 26.1) against the local Monica, following quickstart.md steps 1 to 12, including the Accessibility Inspector audit and VoiceOver
- [ ] T062 Take the pull request's screenshots with the `take-screenshot` skill (Overview, a template page, Relationships, offline, not found, dark, largest text)

---

## Dependencies & execution order

- **Setup (Phase 1)** → **Foundational (Phase 2)** → stories.
- **US1** needs Phase 2. **US2** needs US1's screen and state (T021, T022, T025). **US3** needs US2's
  tabs (T035, T036). **US5** needs the parts drawn (US1–US3) to prove the journey. **US4** needs US3's
  derived file (T042) and US1's header (T023).
- Within a story: tests, then pure types and text, then state and view model, then views, then
  previews.
- **Polish** last.

## Parallel examples

- Phase 2: T004, T005, T006, T007, T008 together; then T009, T010, T014 together.
- US1: T017, T018 together; T020, T023, T024 together after T021.
- US2: T029, T030 together; T033, T034, T036 together.
- US3: T040 alone first; then T042, T044, T045 together.
- Polish: T057, T058 together.

## Implementation strategy

1. **MVP**: Phases 1–4 (US1 and US2): a person can open anybody from People or Search and read who
   they are and their Overview, offline included through the shared part mechanism.
2. **Increment 2**: US3, the template pages and Relationships: the part that differs per account.
3. **Increment 3**: US5's offline journey proven end to end, then US4's quick actions.
4. Each checkpoint runs the unit tests and the previews; the definition of done runs once at the end
   before the pull request.
