---

description: "Tasks to show a contact's whole timeline, paged"
---

# Tasks: A Contact's Whole Timeline

**Input**: Design documents from `specs/015-contact-timeline/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md, quickstart.md

**Tests**: Required by the constitution (Principle III): pure functions tested on their own, repository
tests against `FakeMonica`, view model tests for every state and event, written before the code they
cover. No UI tests (Principle IV).

**Organization**: by user story, in priority order; one pull request.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US3)

---

## Phase 1: Setup

- [X] T001 Run `xcodegen generate` and the unit tests on branch `2026-12-07-contact-timeline` for a green start (commands in `specs/015-contact-timeline/quickstart.md`)

---

## Phase 2: Foundational (blocks every story)

**Purpose**: the pure timeline model, the slices answer, the fake's slices and slice paging, and the repository requests every story uses.

### Tests first

- [X] T002 [P] Write `MonicaTests/Data/ContactPage/WholeTimelineTests.swift`: `TimelineSlice.queryValue` and decoding (unknown slice dropped); `TimelineCounts` from a slices answer (data-model.md `TimelineCounts.upcoming`, `.past`, `.years`; missing upcoming/past → 0, year with count 0 → no section); `WholeTimeline.first(counts:upcoming:past:)`; `merging` appends new rows, skips an id already shown, marks a slice complete on a short page or when rows asked reach `meta.total` (data-model.md `SliceProgress.pagesLoaded`, `.isComplete`); a past page merged while upcoming is incomplete is dropped; `next` (upcoming page n+1, then past, then nil); `sections` (Upcoming first with `counts.upcoming`, years newest first with `counts.years[year]`, a year split across two merges keeps one section and its full count, undated last with the rows' count); `isEmpty`
- [X] T003 [P] Add to `MonicaTests/Data/ContactPage/ContactPageDecodingTests.swift`: a slices answer (contracts/monica-api.md §1) decodes into `TimelineSliceResource`s reading `count`, not `total`

### Implementation

- [X] T004 Create `Monica/Data/ContactPage/WholeTimeline.swift` with `TimelineSlice`, `TimelineCounts`, `SliceProgress`, `WholeTimeline` (`first`, `merging`, `next`, `isEmpty`, `sections`) and `TimelineSection`, as in data-model.md "New" and research.md R2, until T002 passes
- [X] T005 Add `TimelineSliceResource` and `TimelineCounts.init(_ resources:)` to `Monica/Data/ContactPage/ContactPageResource.swift` until T003 passes
- [X] T006 Extend the fake in `Monica/Debug/FakeMonica+ContactPage.swift`: `ContactSheet.upcomingLifeEvents`, `life-events?contact=` honouring `slice`, `page`, `per_page`, the new `life-event-slices?contact=` route with counts from both lists (years from `happened_on`), `ContactRoute.lifeEventSlices` failable through `failingContactRoutes` (contracts/monica-api.md, "Fake instance")
- [X] T007 In `Monica/Debug/FakeMonica+ContactSheets.swift`, give Chandler Bing two upcoming life events and add a contact with 75 past life events over at least four years, one year spanning pages 1 and 2 of 30
- [X] T008 Write `MonicaTests/Data/ContactPage/ContactPageRepositoryTimelineTests.swift` (first part): `wholeTimeline(vaultID:contactID:)` sends the three requests of research.md R1 with their exact query strings and returns `WholeTimeline.first`; `timelinePage(_:page:vaultID:contactID:)` asks `slice` and `page` with `per_page=30` and returns the rows and `meta.total`; 404 → `.notFound`; offline → network error
- [X] T009 Add a "Whole timeline" section to `Monica/Data/ContactPage/ContactPageRepository.swift`: `static let timelinePageSize = 30`, `wholeTimeline(vaultID:contactID:)` (three requests together, as the reminders part does), `timelinePage(_:page:vaultID:contactID:)`, until T008 passes

**Checkpoint**: the data of the whole timeline loads and pages against the fake.

---

## Phase 3: User Story 1 - Read a contact's whole timeline (Priority: P1) 🎯 MVP

**Goal**: "See the whole timeline" opens a screen with Upcoming, then the past by year, full counts, the page's rows.

**Independent Test**: Chandler Bing → Overview → "See the whole timeline": Upcoming (2) then years with their counts; Back returns to the page.

### Tests first

- [X] T010 [P] [US1] Add to `MonicaTests/Data/ContactPage/ContactPageRepositoryTests.swift` and `ContactPageDecodingTests.swift`: the timeline part also asks the slices and fills `ContactTimeline.upcoming` (data-model.md `ContactTimeline.upcoming`); a copy without `upcoming` decodes it as 0; `hasMore` is true with 3 past and 1 upcoming, false with 3 past and none
- [X] T011 [P] [US1] Add to `MonicaTests/ContactPage/ContactPageTextTests.swift`: `timelineDay` with the year for day, month and year precisions (research.md R8), English and French; the Upcoming caption "Upcoming · 2 entries" / "À venir · 2 entrées"
- [X] T012 [P] [US1] Add to `MonicaTests/Vaults/VaultDestinationTests.swift`: `openingTimeline(_:)` appends `.timeline(c)` once; `removingContact(_:)` removes both `.contact(c)` and `.timeline(c)` and keeps the rest in order
- [X] T013 [P] [US1] Write `MonicaTests/ContactPage/ContactTimelineViewModelTests.swift` (first part): `load()` with nothing kept → `loading` then `loaded(first, staleSince: nil)` (data-model.md `ContactTimelineUiState.timeline`); `name` from the kept `.contact` part, nil without (data-model.md `ContactTimelineUiState.name`); failure with nothing kept → `failed(error)`; 404 → `notFound`; session ended → unchanged; empty contact → loaded and `isEmpty`

### Implementation

- [X] T014 [US1] In `Monica/Data/ContactPage/ContactPage.swift` and `ContactPageRepository.swift`, add `ContactTimeline.upcoming` (decoded as 0 when absent) and the new `hasMore`; the timeline part asks the slices alongside its five past rows (research.md R6), until T010 passes
- [X] T015 [P] [US1] In `Monica/ContactPage/ContactPageText.swift`, add the year variant of `timelineDay` and the Upcoming caption; in `Monica/ContactPage/ContactRowViews.swift`, `TimelineRowView(showsYear:)` (default false), until T011 passes
- [X] T016 [P] [US1] In `Monica/Vaults/VaultRoute.swift`, add `VaultsDestination.timeline(ContactDestination)`, `openingTimeline(_:)` and the new `removingContact(_:)`, until T012 passes
- [X] T017 [US1] Create `Monica/ContactPage/ContactTimeline/ContactTimelineUiState.swift` (data-model.md "Screen state": `name`, `timeline`, `more`, `arrived`, derived `footer`) and `ContactTimelineViewModel.swift` with `load()` (data-model.md "State transitions", `load()` row, without the copy yet), until T013 passes
- [X] T018 [US1] Create `Monica/ContactPage/ContactTimeline/ContactTimelineScreen.swift`: `ContactTimelineRoute` (owns the view model, `.task { load() }`) and the stateless `ContactTimelineScreen` drawing every state of contracts/ui.md "States" (except the footer), the principal title "Timeline" + name as one header, section captions as headers, cards of `TimelineRowView` (`showsYear` in Upcoming), the web's empty state, `VaultTabBarView` at the bottom
- [X] T019 [US1] Wire the screen: `onOpenTimeline` from `Monica/ContactPage/ContactOverviewView.swift` (button active, `.disabled` removed) through `ContactScreen.swift` and `ContactRoute`; `VaultsScreen.swift` handles `.timeline` with `makeTimeline` and `onTab`; `Monica/RootView.swift` builds `ContactTimelineViewModel` from `contactPageRepository`
- [X] T020 [US1] Add the strings of research.md R9 (Timeline, Upcoming, empty title and line with `%@`, loading) in English and French to `Monica/Resources/Localizable.xcstrings`
- [X] T021 [P] [US1] Create `Monica/ContactPage/ContactTimeline/ContactTimelineScreen+Previews.swift`: loading, loaded with Upcoming and three years, empty, failed, not found; light, dark, largest Dynamic Type, French

**Checkpoint**: User Story 1 works on the fake; only the first page of each slice is shown.

---

## Phase 4: User Story 2 - Page through a long timeline (Priority: P1)

**Goal**: scrolling to the end loads the next page of 30 until the oldest life event.

**Independent Test**: the 75-event contact: 30, then 60, then 75 rows; one heading for the split year; nothing asked after the last page.

### Tests first

- [X] T022 [US2] Add to `MonicaTests/ContactPage/ContactTimelineViewModelTests.swift`: `loadMore()` → `more = .loading` then rows merged, `more = .idle`, `arrived = n` (data-model.md `ContactTimelineUiState.more`, `.arrived`); a second `loadMore()` while loading asks nothing; nothing asked when `next` is nil; failure → `more = .failed(error)`, rows kept; `tryAgainMore()` asks the same page; 404 → `notFound`; `refresh()` during a page load ignores the late page (research.md R2); `announced()` clears `arrived`; the 75-event contact reaches 75 rows in three pages with upcoming complete first
- [X] T023 [US2] Add to `MonicaTests/Data/ContactPage/ContactPageRepositoryTimelineTests.swift`: later pages of the 75-event contact come in order with `meta.total` 75

### Implementation

- [X] T024 [US2] Add `loadMore()`, `tryAgainMore()`, `announced()` and the load counter to `Monica/ContactPage/ContactTimeline/ContactTimelineViewModel.swift` (data-model.md "State transitions"), until T022 and T023 pass
- [X] T025 [US2] In `Monica/ContactPage/ContactTimeline/ContactTimelineScreen.swift`, add the footer of contracts/ui.md: `ProgressView` whose `.task` calls `onLoadMore`, the failure text with "Try again" (≥ 44 pt), nothing when complete; announce `arrived` ("%lld more entries loaded") and a failed page, then call `onAnnounced` (research.md R3)
- [X] T026 [US2] Add the strings "The next entries could not be loaded." and "%lld more entries loaded" (plural) in English and French to `Monica/Resources/Localizable.xcstrings`; add footer previews (loading, failed) to `ContactTimelineScreen+Previews.swift`

**Checkpoint**: Users Stories 1 and 2 work online.

---

## Phase 5: User Story 3 - Read the timeline offline and keep it fresh (Priority: P2)

**Goal**: the first load is kept and shown at once, "Not up to date" offline, pull to refresh.

**Independent Test**: open online, go offline, reopen: first page at once with the stale notice; the footer says the next ones could not be loaded.

### Tests first

- [X] T027 [P] [US3] Add to `MonicaTests/Data/ContactPage/ContactPageRepositoryTimelineTests.swift`: `wholeTimeline` keeps its answer as the `"wholeTimeline"` row with `syncedAt`; `timelinePage` keeps nothing; `cachedWholeTimeline` reads it back, nil when absent or unreadable; `forget(vaultID:contactID:)` removes it; the contact page's `cachedPart` never returns it (research.md R4)
- [X] T028 [P] [US3] Add to `MonicaTests/ContactPage/ContactTimelineViewModelTests.swift`: kept copy shown at once, then replaced by the answer; offline → `loaded(copy, staleSince: syncedAt)`; a stale line already shown stays until the answer; 404 → `notFound` and the contact's copy forgotten; `refresh()` starts again from the first page and resets `more`

### Implementation

- [X] T029 [US3] In `Monica/Data/ContactPage/ContactPageRepository.swift`, keep the first load as the `"wholeTimeline"` row and add `cachedWholeTimeline(vaultID:contactID:)` (generalise the private `row`/`keep` helpers to a part name), until T027 passes
- [X] T030 [US3] In `ContactTimelineViewModel.swift`, show the copy at once, fall back to it with `staleSince`, forget on 404, and add `refresh()`, until T028 passes
- [X] T031 [US3] In `ContactTimelineScreen.swift`, add `StaleNoticeView` above the sections with its announcement, and `.refreshable { await onRefresh() }`; add a stale preview

**Checkpoint**: every story works, online and offline.

---

## Phase 6: Polish & Cross-Cutting

- [X] T032 Run the `accessibility-reviewer` agent on the change and fix its findings; Accessibility Inspector audit and VoiceOver by hand (quickstart.md, "By hand" 5–6)
- [ ] T033 (to do by hand: no way to tap the simulator from this session) Check by hand on the simulator every step of quickstart.md "By hand", in English and French, light and dark
- [X] T034 [P] Update `docs/FEATURES.md` with the `feature-documentator` skill
- [X] T035 Run the `definition-of-done` skill: `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests, `scripts/check-coverage.sh` (≥ 80%), `LocalizationParityTests` green
- [X] T036 Take screenshots with the `take-screenshot` skill and open the pull request with the `pull-requests` and `commits` skills

---

## Dependencies & Execution Order

- Phase 1 → Phase 2 → US1 → US2 → US3 → Polish.
- Within Phase 2: T002, T003 in parallel; T004 after T002, T005 after T003; T006 → T007; T008 after T004–T007; T009 after T008.
- US2 and US3 both extend the view model and screen of US1, so they follow it; US3 does not depend on US2 except for the footer test in its independent test (T025).

## Parallel Examples

- Phase 2: T002 and T003 (different test files).
- US1: T010, T011, T012, T013 together; then T015 and T016 together while T014 is done.
- US3: T027 and T028 together.

## Implementation Strategy

- **MVP**: Phases 1–3 (User Story 1): the button works and shows the first page of each slice with full counts.
- Then User Story 2 (paging), which completes what the person asked for, then User Story 3 (offline),
  required by the constitution before the pull request. One pull request for the three.
