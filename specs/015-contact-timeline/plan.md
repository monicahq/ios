# Implementation Plan: A Contact's Whole Timeline

**Branch**: `2026-12-07-contact-timeline` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/015-contact-timeline/spec.md`

## Summary

Make "See the whole timeline" on a contact's page open a dedicated screen listing every life event of the
contact: an "Upcoming" section first (nearest first), then the past grouped by year (newest first), each
heading with its full count. Each load asks the instance, together, for the counts of every slice
(`life-event-slices?contact=`) and the first page of the `upcoming` and `past` slices; scrolling to the
end asks the next page of 30, upcoming until it ends, then past. Merging, completeness and sections are
pure, tested functions on a `WholeTimeline` value. The first load is kept in the offline copy as one more
row of the contact (`part = "wholeTimeline"`), so the screen reads offline and is erased with the rest.
The contact page's timeline part also reads the upcoming count, so the button shows when only upcoming
events are hidden.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, warnings as errors)

**Primary Dependencies**: SwiftUI, Observation; no new package

**Storage**: the offline copy (SwiftData `CachedContactPart`, one new part name); no schema change

**Testing**: Swift Testing in `MonicaTests` with `FakeMonica` and `Harness`; no UI tests

**Target Platform**: iOS 18+, iPhone; instance with `life-event-slices` (Monica ≥ v6.0.0-preview.2)

**Project Type**: mobile app (XcodeGen project `Monica`)

**Performance Goals**: copy shown at once; first answer in one round trip (three requests in parallel);
pages of 30

**Constraints**: server is the source of truth, read only, readable offline, WCAG 2.2 AA, English and
French with the web's wording; the API's 60 requests per minute (a page per scroll end stays far below)

**Scale/Scope**: 1 new screen, 3 repository methods, 1 pure model file, ~8 strings, 1 fake route

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|-----------|-------|--------|
| Product context | Same concept, order, counts and words as the web's contact timeline; existing public endpoints only (no Monica change) | Pass |
| I. Simplicity | Methods on the existing `ContactPageRepository`; one pure value type; one view model; no new package, target or table | Pass |
| II. Apple practices | `@Observable @MainActor ContactTimelineViewModel` with one `state`; stateless `ContactTimelineScreen`; `NavigationStack` destination; `.refreshable`, `.task`; no `!` | Pass |
| III. Unit tested | `WholeTimeline` rules, repository against the fake, every view model state and event, destination helpers | Pass |
| IV. No UI tests | Paging decisions in the view model and `WholeTimeline`; the footer only calls `loadMore()`; previews of every state | Pass |
| V. Native | SwiftUI only | Pass |
| VI. Multilingual | Web wording in English and French (R9); plurals reuse `contact_timeline_entries` | Pass |
| VII. Accessible | Headers, one element per row, announced pages and failures, 44 pt buttons, Dynamic Type; `accessibility-reviewer` before the PR | Pass |
| VIII. Offline | Copy at once, "Not up to date", copy erased with the contact, at session end and after 30 days (same store) | Pass |

Post-design re-check: unchanged.

## Project Structure

### Documentation (this feature)

```text
specs/015-contact-timeline/
├── plan.md
├── research.md          # R1–R9
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/Data/ContactPage/
├── ContactPage.swift             # ContactTimeline.upcoming, hasMore
├── ContactPageResource.swift     # TimelineSliceResource (slices answer)
├── ContactPageRepository.swift   # timeline part also asks the slices; "Whole timeline" section:
│                                 # wholeTimeline(…) first load + keep, timelinePage(…), cachedWholeTimeline(…)
└── WholeTimeline.swift (new)     # TimelineSlice, TimelineCounts, SliceProgress, WholeTimeline, TimelineSection
Monica/ContactPage/
├── ContactOverviewView.swift     # button active → onOpenTimeline
├── ContactScreen.swift           # passes onOpenTimeline
├── ContactRowViews.swift         # TimelineRowView(showsYear:)
├── ContactPageText.swift         # timelineDay with the year; upcoming caption
└── ContactTimeline/ (new)
    ContactTimelineUiState.swift, ContactTimelineViewModel.swift,
    ContactTimelineScreen.swift (route + stateless screen), ContactTimelineScreen+Previews.swift
Monica/Vaults/
├── VaultRoute.swift              # VaultsDestination.timeline, openingTimeline, removingContact
└── VaultsScreen.swift            # destination → ContactTimelineRoute; makeTimeline
Monica/RootView.swift             # makeTimeline wiring
Monica/Debug/FakeMonica+ContactPage.swift, FakeMonica+ContactSheets.swift  # slices, slice paging, 75-event contact
Monica/Resources/Localizable.xcstrings

MonicaTests/
├── Data/ContactPage/WholeTimelineTests.swift (new)
├── Data/ContactPage/ContactPageRepositoryTimelineTests.swift (new)
├── Data/ContactPage/ContactPageRepositoryTests.swift, ContactPageDecodingTests.swift  # upcoming
├── ContactPage/ContactTimelineViewModelTests.swift (new)
├── ContactPage/ContactPageTextTests.swift   # dates with the year
└── Vaults/VaultDestinationTests.swift
docs/FEATURES.md                  # feature-documentator
```

**Structure Decision**: single app target; the screen lives under `Monica/ContactPage/ContactTimeline/`
next to the page it extends; its data stays in `ContactPageRepository`, the single source of a contact's
page.

## Complexity Tracking

No violation to justify.
