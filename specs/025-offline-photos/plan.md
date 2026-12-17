# Implementation Plan: Photos readable without a connection

**Branch**: `2026-12-17-offline-photos` | **Date**: 2026-12-17 | **Spec**: [spec.md](spec.md)

## Summary

`AvatarRepository` (memory only, one hour, 200 photos) becomes the single source of every photo and
gains a second layer: a `CachedPhoto` table in the offline copy, written after each successful
download, read before the network, and capped at 200 faces and 30 field pictures. The own photo of
the signed-in person (`ProfileRepository`) goes through it too. View models fill their `avatars` state
synchronously from what the phone holds, so photos show from the first frame. The copy's single
erasure already covers the table. Mirrors Android PR 58 (`../android/specs/030-offline-photos`).

## Technical Context

**Language/Version**: Swift 6, SwiftUI, iOS 18. **Dependencies**: none new. **Storage**: one new
SwiftData model in the existing offline store, schema version 9 with a lightweight stage (the store
has shipped). **Testing**: Swift Testing in `MonicaTests` with fakes and the fake instance; no UI
tests. **Constraints**: photos only in the protected, never backed up, erased-as-one copy; no new
text; VoiceOver unchanged. **Scale**: at most 230 rows of about 5 KB (96 px images).

## Constitution Check

- Simple: no new type of repository, no new target; `AvatarRepository` grows, `ProfileRepository`'s
  own photo dictionary is deleted. Addresses are derived as today, so no column is added to existing
  rows (see research R2): pass.
- Official practices: SwiftData in the existing store, view model state, stateless views: pass.
- Unit tested: repository, migration, view model seeding, erasure: planned below: pass.
- No UI tests, native only, multilingual (no new text), accessible (no UI change): pass.
- Readable offline: this feature is the fix for a gap in principle VIII. It reverses the "photos in
  memory only" rule, so the constitution (PATCH wording: 2.1.0 → 2.1.1), the offline copy contract and
  older specs are amended in the same pull request (research R6).

No Complexity Tracking entry: no new package, target or abstraction.

## Project Structure

### Documentation

```text
specs/025-offline-photos/
├── spec.md, plan.md, research.md, data-model.md, quickstart.md
├── contracts/photos.md
├── checklists/requirements.md
└── tasks.md                 # /speckit-tasks
```

### Source code

```text
Monica/Data/Offline/OfflineSchemaV9.swift        # new: CachedPhoto, V8 models unchanged
Monica/Data/Offline/OfflineSchema.swift          # typealias OfflineSchema = V9, CachedPhoto, plan stage 8 -> 9
Monica/Data/Contacts/AvatarRepository.swift      # offlineCopy, kind, cached(at:), store/trim/404/lifetime
Monica/Data/Profile/ProfileRepository.swift      # photo(_:) through AvatarRepository; drop photos dictionary
Monica/MonicaApp.swift                           # inject the copy into AvatarRepository, avatars into ProfileRepository
Monica/Vaults/{VaultsViewModel,DashboardViewModel}.swift, People/PeopleViewModel.swift,
  ContactPage/ContactViewModel.swift, ContactPage/ContactUiState.swift,
  Account/AccountViewModel.swift, Profile/ProfileViewModel.swift   # seed state.avatars from cached(at:); images as .picture
Monica/Data/Vaults/{Vault.swift,VaultRepository.swift}, Offline/OfflineSchema*.swift  # comments only: "no photo is kept"
MonicaTests/Data/Contacts/AvatarRepositoryTests.swift (+ AvatarRepositoryOfflineTests.swift)
MonicaTests/Data/Offline/OfflinePhotosMigrationTests.swift
MonicaTests/Data/Profile/ProfileRepositoryPhotoTests.swift
MonicaTests/{Vaults,People,ContactPage,Account,Profile}/…  # first-frame photos, offline photos
MonicaTests/Auth/…                                # photos erased at session end
.specify/memory/constitution.md, specs/004-offline-reading/contracts/offline-copy.md,
  docs/architecture.md, docs/FEATURES.md, older specs (supersede notes)
```

**Structure Decision**: single app target, as today.

## Phase 1 outputs

[research.md](research.md), [data-model.md](data-model.md), [contracts/photos.md](contracts/photos.md),
[quickstart.md](quickstart.md). Constitution re-check after design: unchanged, pass.
