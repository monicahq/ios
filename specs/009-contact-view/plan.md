# Implementation Plan: A contact's page

**Branch**: `2026-12-03-contact-view` | **Date**: 2026-12-03 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/009-contact-view/spec.md`

## Summary

People rows, search results and family or relationship rows open a new contact page, pushed on the
vaults' navigation stack (`VaultsDestination.contact`). The page follows the iOS frame of the design:
floating top bar, large face with a favourite star, name, "age · template", quick actions, a facts
card, pill tabs (Overview, the contact's own template pages, Relationships), and on Overview the
Reminders, Immediate family, Groups and Timeline blocks, above the vault's floating tab bar with People
selected.

The page is made of six parts (contact, pages, reminders, relationships, groups, timeline), each asked
on its own by a new `ContactPageRepository` and kept as one `CachedContactPart` record (JSON) in a new
offline schema version, as the dashboard keeps its sections. Template pages are drawn from the new
`GET …/contacts/{c}/pages` endpoint (Monica #8120): the instance writes every value, the app shows
the text and never formats a field, so any template and any field type renders. Immediate family is
derived from relationships and the relationship types' `system_behavior`, as the web scopes it. Every
write control is drawn and disabled. Decisions follow Android pull request #18.

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI (`ScrollView`, `ScrollViewReader`, segmented `Picker`, `openURL`
with its accepted-or-not result), Observation, Foundation (`Date.FormatStyle`, `URLComponents`),
SwiftData (one new model); no new package

**Storage**: offline copy, `OfflineSchemaV5` adds `CachedContactPart` (lightweight stage from V4)

**Testing**: Swift Testing in `MonicaTests`, against `FakeMonica` (new contact routes) and temporary
stores; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS), consuming the Monica JSON API

**Performance Goals**: a kept contact shows within 1 s of the tap (SC-001): copies are read on the
main actor (a handful of small JSON records); every part refreshes in parallel; 8 to 9 requests an
open, within the 60-a-minute limit

**Constraints**: the app formats no template value (FR-008); nothing written to the instance
(FR-017); WCAG 2.2 AA; English and French; no `!`; photos never kept

**Scale/Scope**: one screen with six parts, one repository, one schema version, one navigation
destination, one colour set, about 60 strings

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only public endpoints, including the one added to Monica first (#8120) for this feature; the web's tabs, counts, scopes and wording; the instance writes every value; remaining API gaps (highlighted fields, collapsed sections, ages) wait for Monica with stated fallbacks, never guessed |
| I. Simplicity | No package, target or protocol. One repository, one view model, pure files for derived values. Field types are not modelled as an enum (R3). One generic `PartState` instead of six state enums. No relationship-types cache across contacts until needed |
| II. Apple practices | `@Observable @MainActor` view model with one `state`; stateless `ContactScreen` and subviews; typed `NavigationStack` path; `openURL`; system text styles and SF Symbols; injected repositories and clock; no `!` |
| III. Unit tested | Decoding of every endpoint (including unknown types, integer row ids, missing attributes); the repository (requests, joins, paging, kept parts, 404 forgetting, unreadable copy); pure functions (subtitle, counts, shown values, links, reach, immediate family, repeat phrase, membership dates, timeline years); `ContactUiState` derived values; every part state and event of `ContactViewModel`; navigation paths; migration V4 → V5 |
| IV. No UI tests | Every state of `contracts/ui.md` is a `ContactUiState` asserted in view model tests; previews of the page's states (loading, loaded, stale, part failed, not found, each tab, empty blocks, accessibility size) in light, dark and French; checked by hand |
| V. Native | SwiftUI, Foundation and SwiftData only |
| VI. Multilingual | English and French for every key, web wording and `fr_FR.json` reused (R11); plurals in the catalog; dates the app writes use the person's locale; values written by the instance shown as received |
| VII. Accessible | Headings for the name, blocks and sections; tabs and segments with their selected state; one element per row; words, not colour, for "Overdue" and the favourite; 44 pt targets; accessibility-size layouts; disabled controls announced; Reduce Transparency; edge swipe and escape; new `Action` colour measured at 4.5:1; reviewer agent, Inspector, VoiceOver by hand |
| VIII. Offline | Each part kept after each answer, shown at once, "not up to date" with the oldest date shown, replaced by the answer; erased by `SessionManager` with the store; forgotten on a 404 and with its vault; no exception used (no write is active) |

**Result**: PASS. Re-checked after Phase 1 design: PASS. One point recorded in Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/009-contact-view/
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
├── MonicaApp.swift                             # builds ContactPageRepository
├── RootView.swift                              # makeContact(vaultID, contactID)
├── Data/
│   ├── ContactPage/
│   │   ├── ContactPage.swift                   # NEW: ContactPart, ContactSummary, ContactPages, ContactReminders,
│   │   │                                       #      ContactRelationships, ContactGroups, ContactTimeline
│   │   ├── ContactPageResource.swift           # NEW: decoding of the 8 answers into the parts
│   │   ├── ContactPages+Derived.swift          # NEW: filled, counts, shown values, links, reach (pure)
│   │   ├── ImmediateFamily.swift               # NEW: parents, children, partners (pure)
│   │   └── ContactPageRepository.swift         # NEW: part(_:vaultID:contactID:), cachedPart, forget
│   ├── Contacts/ContactRepository.swift        # forget(vaultID:) also removes contact parts
│   ├── Dashboard/Dashboard.swift               # ReminderDateResource: answer, cancelled_reason
│   └── Offline/OfflineSchema.swift             # OfflineSchemaV5 + CachedContactPart + stage
├── Debug/
│   └── FakeMonica+ContactPage.swift            # NEW: routes 1–8 with Chandler and Ross
├── ContactPage/
│   ├── ContactScreen.swift                     # NEW: ContactRoute + stateless ContactScreen
│   ├── ContactScreen+Previews.swift            # NEW
│   ├── ContactHeaderView.swift                 # NEW: face, star, name, subtitle, badges, quick actions
│   ├── ContactFactsView.swift                  # NEW
│   ├── ContactTabsView.swift                   # NEW: pill tabs
│   ├── ContactOverviewView.swift               # NEW: the four blocks
│   ├── TemplatePageView.swift                  # NEW: sections and fields
│   ├── RelationshipsView.swift                 # NEW
│   ├── ContactPageText.swift                   # NEW: subtitle, repeat phrase, dates, years (pure)
│   ├── ContactUiState.swift                    # NEW: PartState, ContactTab, derived tabs/facts/actions
│   └── ContactViewModel.swift                  # NEW
├── People/
│   ├── PeopleScreen.swift                      # onOpen(contactID)
│   └── PeopleRowView.swift                     # a button opening the contact
├── Search/
│   ├── SearchScreen.swift                      # onOpen(vaultID, contactID)
│   └── SearchRowView.swift                     # a button opening the contact
├── Vaults/
│   ├── VaultRoute.swift                        # ContactDestination, VaultsDestination.contact, tab follows input
│   └── VaultsScreen.swift                      # .contact destination, back-to-tab path
├── Theme/                                      # Action colour symbol (generated)
└── Resources/
    ├── Assets.xcassets/Colors/Action.colorset  # NEW: light + dark, 4.5:1
    └── Localizable.xcstrings                   # new keys, en + fr

MonicaTests/
├── Data/ContactPage/ContactPageDecodingTests.swift     # NEW
├── Data/ContactPage/ContactPageRepositoryTests.swift   # NEW
├── Data/ContactPage/ContactPagesTests.swift            # NEW
├── Data/ContactPage/ImmediateFamilyTests.swift         # NEW
├── ContactPage/ContactPageTextTests.swift              # NEW
├── ContactPage/ContactUiStateTests.swift               # NEW
├── ContactPage/ContactViewModelTests.swift             # NEW (+ Harness+ContactPage.swift)
├── Data/Offline/OfflineMigrationTests.swift            # V4 → V5
├── Data/Contacts/ContactRepositoryTests.swift          # forget removes parts
└── Vaults/VaultDestinationTests.swift                  # contact destinations, back to a tab

docs/architecture.md, docs/FEATURES.md                  # ContactPageRepository, CachedContactPart, the page
```

**Structure Decision**: the single app target and its feature folders. The page's data goes in
`Data/ContactPage` (its own repository, apart from People's list), the screen family in `ContactPage/`,
navigation types stay in `Vaults/` with the stack.

## Complexity Tracking

| Point | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Immediate family is computed on the phone from relationships and `system_behavior` (the principle is never to re-implement server rules) | The API has no immediate-family answer; the design and the web show it on Overview (research R4). Android does the same | Leaving the block out loses half of Overview; asking Monica for one more endpoint was not requested now, and `system_behavior` is the API's documented way to tell these types apart. To replace by the instance's answer if Monica adds one |
