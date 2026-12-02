# Implementation Plan: Contact Search

**Branch**: `2026-12-02-contact-search` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/008-contact-search/spec.md`

## Summary

The dashboard's search button, which is disabled today, is enabled and pushes a Search screen onto the
vaults' navigation stack. That screen uses the system search bar, presented on arrival, and a
segmented "This vault / Every vault" control that stays visible. It lists the people the web's vault
search finds, 25 a page: initials face, name and where the words were found ("Employer · Schrute
Farms"), with the words typed in bold. A new `SearchRepository` asks
`GET /vaults/{v}/search?group=people` and keeps nothing (the server-search exception of Principle
VIII). `SearchViewModel` waits 300 ms after typing stops, like People, and shows only the latest
answer. When the instance cannot be reached, it searches the existing copy of People through a new
`ContactRepository.keptPeople(vaultID:)`, under a notice saying the results are partial and how old
they are. HTTP 503 becomes a new `AuthError.unavailable`, so search shows the web's "Search is
unavailable right now" and every other screen says the instance cannot answer for a moment.

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI (`searchable`, `ContentUnavailableView`, segmented `Picker`),
Observation, Foundation (`AttributedString`, diacritic-insensitive `range(of:)`), SwiftData (read
only, existing copy); no new package

**Storage**: none new. Reads the existing `CachedContact`, `Freshness` and cached vaults; writes nothing

**Testing**: Swift Testing in `MonicaTests`, against `FakeMonica` (new search route) and temporary
stores; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS), consuming the Monica JSON API

**Performance Goals**: an answer within about 1 s of the last keystroke (300 ms pause plus one request);
at most two requests for an 8-letter word typed at a normal pace (SC-002); an offline search over a
few thousand kept contacts in well under 100 ms on the main actor (an in-memory filter)

**Constraints**: online answers never kept (FR-015); falls back on the copy only for network errors
(FR-015c); 60 requests a minute; WCAG 2.2 AA; English and French; no `!`

**Scale/Scope**: one screen, one endpoint, one new error case, one new navigation destination,
~25 strings

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only the public search endpoint, as the web's Search page uses it; web wording and French reused; the instance decides who matches and in which order online; no Monica change |
| I. Simplicity | No package, target or protocol. One repository with one function, one view model, one pure text file. The debounce copies People's six lines rather than adding swift-async-algorithms (R3). `VaultTopBarButton` gains an optional action instead of a second button type |
| II. Apple practices | `@Observable @MainActor` view model with one `state`; stateless `SearchScreen`; the system `searchable` bar and `ContentUnavailableView`; injected `pause`; typed `NavigationStack` path; no `!` |
| III. Unit tested | `SearchText` (words, length, matching, bold, offline matches, row label), decoding, `SearchRepository` (request, paging, 422/503/404/network), `keptPeople`, 503 mapping, `SearchUiState` derived values, every phase and event of `SearchViewModel`, the path's switching |
| IV. No UI tests | Every phase of `contracts/ui.md` is a `SearchUiState` asserted in view model tests; previews of each in light, dark, largest text and French |
| V. Native | SwiftUI and Foundation only |
| VI. Multilingual | Keys in English and French (R15), French copied from the web's `fr_FR.json`; plurals through the catalog; relative time from the existing formatter |
| VII. Accessible | One VoiceOver element per row with a spoken label; announcements for every phase; segmented control and search field labelled; bold rather than colour; 44 pt targets; accessibility-size layout; system back, edge swipe, escape; reviewer agent, Inspector, VoiceOver by hand |
| VIII. Offline | Named exception: searches answered by the server are not kept (FR-015). The screen stays useful offline by reading the existing copy, read only, with the "not up to date" date; nothing is stored, so erasure is unchanged |

**Result**: PASS. One point recorded below (Complexity Tracking). Re-checked after Phase 1 design:
PASS. The design adds nothing beyond this table.

## Project Structure

### Documentation (this feature)

```text
specs/008-contact-search/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/
├── RootView.swift                          # makes SearchViewModel (SearchRepository)
├── MonicaApp.swift                         # builds SearchRepository
├── Auth/
│   ├── AuthError.swift                     # case unavailable + message
│   └── SessionManager.swift                # authorizedGet: 503 → .unavailable
├── Data/
│   ├── ApiError.swift                      # decoded(): 503 → .failed(.unavailable)
│   ├── Contacts/
│   │   ├── Contact.swift                   # KeptPerson
│   │   └── ContactRepository.swift         # keptPeople(vaultID:)
│   └── Search/
│       ├── Search.swift                    # NEW: SearchScope, PersonFound, Match, SearchPage
│       ├── SearchResource.swift            # NEW: decoding of the answer
│       └── SearchRepository.swift          # NEW: people(vaultID:query:scope:page:)
├── Debug/
│   ├── FakeMonica.swift                    # Settings.searchUnavailable, route hook
│   ├── FakeMonica+Contacts.swift           # Contact.isArchived
│   └── FakeMonica+Search.swift             # NEW: the search route
├── Search/
│   ├── SearchScreen.swift                  # NEW: SearchRoute + stateless SearchScreen
│   ├── SearchRowView.swift                 # NEW: one row
│   ├── SearchScreen+Previews.swift         # NEW: every phase, light/dark/largest/French
│   ├── SearchText.swift                    # NEW: pure words, matching, bold, row label
│   ├── SearchUiState.swift                 # NEW
│   └── SearchViewModel.swift               # NEW
├── Vaults/
│   ├── VaultRoute.swift                    # VaultsDestination, SearchDestination; onSearch
│   ├── VaultsScreen.swift                  # path: [VaultsDestination]; .search destination
│   ├── DashboardScreen.swift               # search button enabled → onSearch
│   └── VaultTopBarView.swift               # VaultTopBarButton(action:) — nil stays disabled
└── Resources/Localizable.xcstrings         # new keys, en + fr

MonicaTests/
├── Search/SearchTextTests.swift            # NEW
├── Search/SearchUiStateTests.swift         # NEW
├── Search/SearchViewModelTests.swift       # NEW (+ Harness+Search.swift)
├── Data/Search/SearchDecodingTests.swift   # NEW
├── Data/Search/SearchRepositoryTests.swift # NEW
├── Data/Contacts/ContactRepositoryTests.swift  # keptPeople
├── Data/ApiErrorTests.swift                # 503
├── Auth/…                                  # authorizedGet 503
└── Vaults/VaultDestinationTests.swift      # path with a search destination

docs/architecture.md, docs/FEATURES.md      # SearchRepository, AuthError.unavailable, Search screen
```

**Structure Decision**: the single app target and its feature folders, as in 007. Search data goes
in `Data/Search` beside `Data/Contacts`. The screen family gets its own `Search/` folder. Navigation
types stay in `Vaults/`, where the vaults' stack lives.

## Complexity Tracking

| Point | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Offline matching re-implements a simple "every word, ignoring case and accents" rule (the principle is never to re-implement server rules) | Principle VIII and the clarification of 2026-12-02: offline, the person must still find who the phone knows, and be told the answer is partial (research R4) | Disabling search offline leaves no way to find someone by a detail without network. Online, the instance's search is always used and the copy is never consulted |
