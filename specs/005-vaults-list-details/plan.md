# Implementation Plan: Vault Card Details

**Branch**: `2026-11-30-vaults-list-details` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/005-vaults-list-details/spec.md`

## Summary

The vault cards gain what Monica PR #8062 now returns: the web order, when each vault was last
opened, up to four faces of its newest contacts, and the number of dates this month. The repository
asks for `sort=recent` and reads three new optional attributes; the offline copy moves to schema
version 2 with a lightweight migration that adds them (faces without photo addresses); photos are
fetched through `SessionManager` with the session's token, only from the instance, and kept in memory
for an hour by a new `AvatarRepository`; what each card shows is decided by one pure, tested
function (`VaultCard`). Same scope and decisions as the Android feature (monicahq/android #13).

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI, Observation, SwiftData, Foundation (`URLSession`,
`RelativeDateTimeFormatter`); no new package

**Storage**: the offline copy's SwiftData store, schema V1 → V2 (lightweight); photos in memory only

**Testing**: Swift Testing in `MonicaTests`, against `FakeMonica` and temporary stores; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS), consuming the Monica JSON API

**Performance Goals**: the list shows within 2 s after sign-in (SC-002); photos arrive after the
cards without moving them

**Constraints**: offline readable (principle VIII); no photo on disk; token sent only to the
instance; WCAG 2.2 AA; English and French

**Scale/Scope**: up to a few hundred vaults (pages of 100), at most 4 faces each, 200 photos in memory

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only `/api/v1`, extended first in Monica (#8062); order and counts computed by the instance (FR-008); web words and translations |
| I. Simplicity | No package, no target, no protocol. One new repository (photos need a cache and a session check, used by one view model now and by contacts later), one pure function file, one schema version. Faces stored as a `Codable` array, not a new model |
| II. Apple practices | `@Observable @MainActor` view model with one `state`; stateless `VaultsScreen`/`VaultCardView`; repositories as source of truth; `async` with injected dependencies; `.task(id:)` for photo loading; no `!` |
| III. Unit tested | Tests for repository (sort, decoding, copy), migration, `AvatarRepository`, `VaultCard`, `relativeTime`, view model photo loading, `SessionManager.authorizedImage` |
| IV. No UI tests | Every card state is a `VaultCard` value tested in unit tests; previews of each state in light and dark |
| V. Native | SwiftUI and Apple frameworks only; no `AsyncImage` workaround, no web view |
| VI. Multilingual | Six keys, English and French, from Monica's `lang/`; plurals by the catalog; dates by `RelativeDateTimeFormatter` |
| VII. Accessible | Card stays one button with a full spoken label; faces hidden; 4.5:1 / 3:1 measured; accessibility sizes laid out; reviewer agent, Inspector audit, VoiceOver by hand |
| VIII. Offline | New details kept in the copy (schema V2, migration tested), shown with the existing notice; photos never stored; owner change empties the photo cache; erasure unchanged |

**Result**: PASS, no violation. Re-checked after Phase 1 design: PASS (the design added
`SessionManager.authorizedImage` and an `accept` parameter on `MonicaClient.send`, both within the
existing session rules).

## Project Structure

### Documentation (this feature)

```text
specs/005-vaults-list-details/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/vault-card.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
Monica/
├── MonicaApp.swift                  # creates AvatarRepository, passes it to VaultsViewModel
├── Auth/
│   ├── MonicaClient.swift           # send(…, accept:)
│   └── SessionManager.swift         # authorizedImage(at:), shared private request path
├── Data/
│   ├── Contacts/AvatarRepository.swift   # NEW: photos in memory, 1 h, 200, owner check
│   ├── Offline/OfflineSchema.swift  # OfflineSchemaV2, CachedFace, lightweight stage
│   ├── Offline/OfflineCopy.swift    # opens V2
│   └── Vaults/
│       ├── Vault.swift              # lastVisitedAt, faces, upcomingReminderCount, Face
│       └── VaultRepository.swift    # sort=recent, copy of the new fields
├── Debug/FakeMonica*.swift          # new attributes, sort, avatar route, .data answer
├── Offline/
│   ├── RelativeTime.swift           # NEW: relativeTime, localizedBundle(for:)
│   └── StaleNotice.swift            # uses them
├── Vaults/
│   ├── VaultCard.swift              # NEW: what a card shows, spoken label
│   ├── VaultCardView.swift          # draws VaultCard, FaceView
│   ├── VaultsScreen.swift           # now, avatars; route runs loadAvatars
│   ├── VaultsUiState.swift          # avatars, faceAddresses
│   └── VaultsViewModel.swift        # loadAvatars()
└── Resources/Localizable.xcstrings  # six keys, en + fr

MonicaTests/
├── Auth/SessionManagerImageTests.swift      # NEW
├── Data/Contacts/AvatarRepositoryTests.swift # NEW
├── Data/Offline/OfflineMigrationTests.swift  # NEW
├── Data/Vaults/VaultRepositoryTests.swift    # sort, new attributes, copy
├── Offline/RelativeTimeTests.swift           # NEW (StaleNoticeTests updated)
└── Vaults/
    ├── VaultCardTests.swift                  # NEW
    └── VaultsViewModelTests.swift            # photos

docs/architecture.md, docs/FEATURES.md       # schema V2, photos in memory, the feature
```

**Structure Decision**: the existing single app target and feature folders; one new data folder
(`Data/Contacts`) for the first contact data, as `docs/architecture.md` lays out.

## Complexity Tracking

No violation to justify.
