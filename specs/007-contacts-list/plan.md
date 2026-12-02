# Implementation Plan: People (the contacts of a vault)

**Branch**: `2026-12-02-contacts-list` | **Date**: 2026-12-02 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/007-contacts-list/spec.md`

## Summary

The vault's People tab shows its contacts as the design's iOS frame draws them and as the web's
People screen lists them: a large title, a search field, a segmented Everybody / Favourites /
Partial filter, then letter-grouped rounded cards (face, name, star, "Me", the vault's first list
column, how long ago they last spoke) with a letter index on the right. A new `ContactRepository`
asks `GET /vaults/{v}/contacts` 100 people a page (filter, `sort=name`, query) and keeps each contact
as one `CachedContact` record with sync fields and a position per filter (schema V4); searches are
answered by the instance online and by the copy offline. `PeopleViewModel` holds one `PeopleUiState`
(list, filter, query, paging, stale). `VaultRoute` replaces the dashboard as the vault's destination:
it keeps the Dashboard and People screens alive and switches them with the shared tab bar. The
dashboard's top bar becomes `VaultTopBarView`, shared, with a disabled "More" button on People;
Things, Knowledge and Add somebody stay disabled.

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI, Observation, SwiftData, Foundation (`URLSession`,
`RelativeDateTimeFormatter`, `DateComponentsFormatter`); no new package

**Storage**: the offline copy's SwiftData store, schema V3 → V4 (lightweight, one new model); photos
in memory only (existing `AvatarRepository`)

**Testing**: Swift Testing in `MonicaTests`, against `FakeMonica` and temporary stores; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS), consuming the Monica JSON API

**Performance Goals**: copy on screen in under 0.5 s after the tab (SC-002); first page within 2 s
online in 95% of cases; a search answer within 1 s of the last keystroke (300 ms pause + one request,
SC-003); lazy rows for thousands of contacts

**Constraints**: offline readable (principle VIII, searches exempt); the instance's order and search
never recomputed online; no photo on disk; WCAG 2.2 AA; English and French; 60 requests a minute

**Scale/Scope**: one screen, one endpoint, 100 rows a page, three filters, one shared top bar and tab
bar

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only the public "List contacts" endpoint; the web's People screen decides who, in which order, the filters and the second line (its list columns); web wording and French reused; no Monica change |
| I. Simplicity | No package, target or protocol. One repository, one model, four pure functions. `VaultTopBarView` and `ContactResource` are extracted because they now have two consumers. The tab bar stays custom (R8) |
| II. Apple practices | `@Observable @MainActor` view model with one `state`; stateless `PeopleScreen`; repository as source of truth; injected `pause` for the debounce; native `List`, segmented `Picker`, `ScrollViewReader`; no `!` |
| III. Unit tested | Repository (requests, decoding, copy rules, 404), migration V3 → V4, `secondLine`, `indexLetter`, `shortElapsed`, `matches`, `PeopleUiState` derived values, every view model state and event |
| IV. No UI tests | Each screen state is a `PeopleUiState` asserted in view model tests; previews of each state in light, dark and largest text |
| V. Native | SwiftUI and Apple frameworks only |
| VI. Multilingual | ~20 keys in English and French, web wording where it exists; short elapsed times and "Today" by Foundation formatters |
| VII. Accessible | Headings (title, letters), one element per row with a spoken label, adjustable index, segmented control states, disabled controls announced dimmed, 44 pt targets, Reduce Motion on index scrolling, accessibility-size layout; reviewer agent, Inspector, VoiceOver by hand |
| VIII. Offline | Each contact a record with the five sync fields through `reconcile`; copy shown at once with the notice; offline search over the copy; relative times computed when shown; no photo stored; erasure unchanged; 404 forgets; search answers not kept (named exception) |

**Result**: PASS. Two points recorded below (Complexity Tracking). Re-checked after Phase 1 design:
PASS, nothing added beyond the table.

## Project Structure

### Documentation (this feature)

```text
specs/007-contacts-list/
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
├── RootView.swift                          # makes PeopleViewModel too (ContactRepository)
├── Contacts/FaceView.swift                 # gains a size (40 pt rows)
├── Data/
│   ├── ApiPage.swift                       # MOVED from Dashboard.swift: DashboardPage → ApiPage, Lossy
│   ├── Contacts/
│   │   ├── Contact.swift                   # NEW: ContactFilter, ContactRow, ContactPage, secondLine, indexLetter, matches
│   │   ├── ContactResource.swift           # MOVED from Dashboard.swift, more optional fields, columns
│   │   └── ContactRepository.swift         # NEW: pages, copy per filter, forget
│   ├── Dashboard/Dashboard.swift           # loses ContactResource and the page type
│   └── Offline/OfflineSchema.swift         # OfflineSchemaV4, CachedContact, stage V3 → V4
├── Debug/
│   ├── FakeMonica+Contacts.swift           # NEW: contacts route (filters, query, pages, columns)
│   └── FakeMonica+Dashboard.swift          # contacts route moved out
├── Offline/RelativeTime.swift              # shortElapsed
├── People/
│   ├── PeopleScreen.swift                  # NEW: route + stateless screen
│   ├── PeopleRowView.swift                 # NEW: one row
│   ├── LetterIndexView.swift               # NEW: the letter index
│   ├── PeopleScreen+Previews.swift         # NEW: every state, light/dark/largest text
│   ├── PeopleUiState.swift                 # NEW
│   └── PeopleViewModel.swift               # NEW
├── Vaults/
│   ├── VaultRoute.swift                    # NEW: VaultTab, both screens, the tab bar
│   ├── VaultTopBarView.swift               # NEW: MOVED out of DashboardScreen
│   ├── VaultTabBarView.swift               # RENAMED from DashboardTabBarView, selection + People enabled
│   ├── DashboardScreen.swift               # uses VaultTopBarView; tab bar drawn by VaultRoute
│   ├── DashboardViewModel.swift            # 404 also forgets the vault's contacts
│   └── VaultsScreen.swift                  # VaultDestination(id, tab) → VaultRoute
└── Resources/Localizable.xcstrings         # new keys, en + fr; "Add somebody"

MonicaTests/
├── Data/Contacts/ContactRepositoryTests.swift   # NEW
├── Data/Contacts/ContactDecodingTests.swift     # NEW
├── Data/Contacts/ContactTests.swift             # NEW: secondLine, indexLetter, matches
├── Data/Offline/OfflineMigrationTests.swift     # V3 → V4
├── Auth/SessionManagerOfflineTests.swift        # contacts erased at session end
├── Offline/RelativeTimeTests.swift              # shortElapsed
└── People/PeopleViewModelTests.swift            # NEW (and PeopleUiState derived values)

docs/architecture.md, docs/FEATURES.md           # schema V4, ContactRepository, VaultRoute, People
```

**Structure Decision**: the single app target and its feature folders. Contact data joins
`Data/Contacts` (beside `AvatarRepository`); the People screen gets its own `People/` folder, as each
screen family has one; what both vault screens share (`VaultRoute`, top bar, tab bar) stays in
`Vaults/`.

## Complexity Tracking

| Point | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| A custom tab bar and a `VaultRoute` keeping both screens alive, not a `TabView` (`specs/006-vault-dashboard` R9 planned one once People works) | Things, Knowledge and Add somebody must show disabled, and the vault is pushed in the vaults' `NavigationStack` (research R8) | `TabView`: cannot show a disabled tab and is advised against inside a pushed screen; plain `switch`: loses each screen's scroll and rows at every switch |
| Offline search re-implements a simple name/nickname match (principle: never re-implement server rules) | Principle VIII: the list must stay usable offline, and finding a name is what it is used for | Disabling search offline: a list of hundreds with no way to find somebody; online, the instance's search is always used (research R6) |
