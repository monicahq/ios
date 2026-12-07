# Implementation Plan: Mark a contact as a favourite from their page

**Branch**: `2026-12-07-contact-favorite` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/012-contact-favorite/spec.md`

## Summary

The star on the face of a contact's page becomes a button, always shown: filled for a favourite,
outlined otherwise. A tap asks the instance for the opposite state with the existing
`PUT /api/v1/vaults/{vault}/contacts/{contact}/favourite` (body `{"favourite": true|false}`). The star
changes only when the instance answers; its answer (the contact as it now reads) replaces the contact
part of the offline copy. A failure keeps the star and shows a message in words. The work fits in
the existing contact page: one repository method, one view model event, one state field, the header
view and six strings. No new type of screen, no new dependency.

## Technical Context

**Language/Version**: Swift 6 (language mode 6, complete concurrency checking), warnings are errors

**Primary Dependencies**: SwiftUI, Observation, SwiftData (offline copy), Foundation (`URLSession`
through `MonicaClient`); no new package

**Storage**: the existing offline copy (`CachedContactPart`, contact part), updated with the
instance's answer; no schema change

**Testing**: Swift Testing in `MonicaTests`, against the fake instance (`FakeMonica`, `Harness`); no
UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS) talking to the Monica JSON API

**Performance Goals**: the star shows the confirmed state within 2 s on a normal connection (SC-002),
progress shown at once

**Constraints**: a write reaches the instance first, never queued (constitution VIII, FR-009); WCAG
2.2 AA (44 pt target, VoiceOver button with state, Reduce Motion); English and French strings

**Scale/Scope**: one control on one screen; 1 endpoint

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
| --- | --- | --- |
| Product context | Existing API endpoint, same wording as the web (`Add :name to favourites`...), web behaviour read first (spec header) | Pass |
| I. Simplicity | No new type of file, protocol or target: a method on `ContactPageRepository`, an event on `ContactViewModel`, a field on `ContactUiState` | Pass |
| II. Apple practices | UDF: the screen draws `state.favourite` and forwards `onToggleFavourite`; `async throws(ApiError)` repository; dependencies injected; no `!` | Pass |
| III. Unit tested | Repository tests (request, body, copy, errors), view model tests for every `FavouriteChange` and each error, fake route tests | Pass |
| IV. No UI tests | Every decision (what to send, when to refuse a tap, which message) is in the view model; previews for each star state | Pass |
| V. Native | SwiftUI only | Pass |
| VI. Multilingual | 6 new keys in English and French, web wording reused (`lang/fr_FR.json`) | Pass |
| VII. Accessible | Star is its own button element with label, selected state, 44 pt target, announcements, Reduce Motion; `accessibility-reviewer` and Inspector audit before the PR | Pass |
| VIII. Offline | Named exception "action that writes"; offline the tap fails with a message; a confirmed answer updates the copy; erasure unchanged (same table) | Pass |

Re-check after Phase 1: unchanged, all pass. No Complexity Tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/012-contact-favorite/
├── plan.md              # This file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/
│   ├── monica-api.md    # The endpoint used, as the app calls it
│   └── ui.md            # The star button: looks, states, VoiceOver
└── tasks.md             # Phase 2 (/speckit-tasks)
```

### Source Code (repository root)

```text
Monica/
├── Data/ContactPage/
│   └── ContactPageRepository.swift   # + setFavourite(_:vaultID:contactID:), keeps the answer
├── ContactPage/
│   ├── ContactUiState.swift          # + FavouriteChange, state.favourite
│   ├── ContactViewModel.swift        # + toggleFavourite(), dismissFavouriteMessage()
│   ├── ContactHeaderView.swift       # star always shown, as a button
│   ├── ContactScreen.swift           # wires onToggleFavourite, message card, announcements
│   └── ContactScreen+Previews.swift  # previews: outlined, filled, saving, failed
├── Debug/
│   ├── FakeMonica+ContactPage.swift  # + PUT …/favourite, rewrites the sheet's is_favourite
│   └── FakeMonica+Vaults.swift       # routes PUT under /api/v1/vaults to it
└── Resources/Localizable.xcstrings   # + 6 keys, en and fr

MonicaTests/
├── Data/ContactPage/ContactPageRepositoryFavouriteTests.swift
└── ContactPage/ContactViewModelFavouriteTests.swift

docs/FEATURES.md                      # new entry (feature-documentator)
```

**Structure Decision**: the feature lives where the contact page already lives
(`Monica/ContactPage`, `Monica/Data/ContactPage`), tests mirror it in `MonicaTests`.

## Complexity Tracking

None.
