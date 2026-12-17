---
description: "Tasks for Photos readable without a connection"
---

# Tasks: Photos readable without a connection

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/photos.md](contracts/photos.md)

**Tests**: Swift Testing in `MonicaTests`, written with the code, fakes only. No UI tests.

## Phase 1: Foundational (blocks every story)

- [X] T001 Add `Monica/Data/Offline/OfflineSchemaV9.swift`: the models of version 8 unchanged plus `CachedPhoto` (properties and rules of `data-model.md` `CachedPhoto.localID`, `.serverID`, `.syncState`, `.serverUpdatedAt`, `.syncedAt`, `.kind`, `.content`), with the SPDX header.
- [X] T002 Point `OfflineSchema` at version 9, add the `CachedPhoto` typealias and the lightweight stage 8 → 9 in `Monica/Data/Offline/OfflineSchema.swift`.
- [X] T003 [P] Test `MonicaTests/Data/Offline/OfflinePhotosMigrationTests.swift`: a store written with version 8 opens with version 9 and keeps its rows (model on `OfflineKnowledgeMigrationTests`).
- [X] T004 Give `AvatarRepository` (`Monica/Data/Contacts/AvatarRepository.swift`) the `OfflineCopy`, `PhotoKind` and the contract of `contracts/photos.md`: `avatar(at:kind:)` as memory → copy younger than an hour (`CachedPhoto.syncedAt`) → instance; keep a 200 image answer (`image/*`) in memory and copy; 404 drops the row and the memory entry; any other failure returns the stale row; trim each kind to 200 faces / 30 pictures by `syncedAt` (`CachedPhoto.kind`); `cached(at:)`; `forget(_:)`; no copy (`context == nil`) means memory only.
- [X] T005 Inject the copy in `Monica/MonicaApp.swift` and in the test harness (`MonicaTests/Support/Fakes.swift`, `MonicaTests/Data/Contacts/AvatarRepositoryTests.swift` existing cases keep passing).
- [X] T006 [P] Tests `MonicaTests/Data/Contacts/AvatarRepositoryOfflineTests.swift`: shown again by a new repository on the same copy (restart), fresh photo not fetched again, stale photo fetched again and kept when the instance fails, 404 dropped, non-image and foreign address never kept, caps per kind (200 / 30) with faces never pushed out by pictures, another session never sees the photos, no copy means memory only.

**Checkpoint**: photos persist in the copy; no screen uses it yet.

## Phase 2: User Story 1 - Faces stay visible without a connection (P1)

**Goal**: contact faces, related people and vault cards show offline and from the first frame.
**Independent test**: [quickstart.md](quickstart.md) steps 2 to 4 on the Contacts, vault dashboard, vaults list and contact page.

- [X] T007 [US1] `Monica/ContactPage/ContactUiState.swift` (`face(of:)`, `relatedAddresses`) and the equivalent address derivations of `Monica/Vaults/DashboardViewModel.swift`, `Monica/Vaults/VaultsViewModel.swift` and `Monica/People/PeopleViewModel.swift`: derive the photo address from ids, `hasPhoto` and the instance base also when the data comes from the copy (remove the "online only / fresh only" gating that existed because photos were not kept); a vault card face read from the copy uses the contact avatar address of research R2.
- [X] T008 [US1] Fill `state.avatars` from `AvatarRepository.cached(at:)` when each view model shows rows, in `ContactViewModel`, `PeopleViewModel`, `VaultsViewModel`, `DashboardViewModel` (`Monica/ContactPage/`, `Monica/People/`, `Monica/Vaults/`), so no initials flash; `loadAvatars()` / `loadAvatar(for:)` then refresh and update.
- [X] T009 [P] [US1] Tests per view model (`MonicaTests/People`, `Vaults`, `ContactPage`): photo in the first state built from the copy, offline photo shown with the stale notice state, unknown person keeps initials, refresh replaces it, related people's photos offline (`ContactRelatedPhotoTests`).
- [X] T010 [US1] Update `Monica/Debug/FakeMonica*.swift` only if a case above needs the fake to serve a photo or a 404 on demand.

**Checkpoint**: User Story 1 works alone and is the MVP.

## Phase 3: User Story 2 - Own photo and pictures of pages (P2)

**Goal**: account button, Profile and image fields stay visible offline.
**Independent test**: [quickstart.md](quickstart.md) steps 2 to 3 on the account button, Profile and a page with an image field.

- [X] T011 [US2] `Monica/Data/Profile/ProfileRepository.swift`: `photo(_:)` goes through `AvatarRepository` (`kind: .face`, address `/api/v1/me/photo/{size}` from `Profile.hasPhoto`), delete the `photos` dictionary and its owner logic, add `cachedPhoto(_:)`; `uploadPhoto` forgets both sizes (research R7); wire the dependency in `Monica/MonicaApp.swift`.
- [X] T012 [US2] Seed `state.photo` from the cached photo in `Monica/Account/AccountViewModel.swift` and `Monica/Profile/ProfileViewModel.swift`.
- [X] T013 [US2] Load the images and avatar fields of a contact's page with `kind: .picture` and seed them from the copy in `Monica/ContactPage/ContactViewModel.swift` (`ContactUiState.imageAddresses`).
- [X] T014 [P] [US2] Tests `MonicaTests/Data/Profile/ProfileRepositoryPhotoTests.swift` (offline, no photo, replaced photo forgotten, both sizes), `MonicaTests/Account` and `MonicaTests/Profile` view model seeding, `MonicaTests/ContactPage` pictures offline and their cap.

## Phase 4: User Story 3 - Privacy rules (P1)

**Goal**: nothing outlives the session, nothing is backed up.
**Independent test**: [quickstart.md](quickstart.md) step 5.

- [X] T015 [US3] Tests in `MonicaTests/Auth` (session end through log-out, instance switch, session ended, renewal refused) and `MonicaTests/Data/Offline/OfflineCopyTests.swift` (30 days, another owner, signed out): no `CachedPhoto` remains and a new `AvatarRepository` returns nothing; the photos of the first account never reach a second one.
- [X] T016 [US3] Check by test or by reading that the copy's folder keeps `isExcludedFromBackup` and Data Protection with photos in it (`OfflineCopyTests`); add the assertion if missing.

## Phase 5: Polish

- [X] T017 [P] Amend the documents of research R6: `.specify/memory/constitution.md` (Principle VIII, version 2.1.1, dates), `specs/004-offline-reading/contracts/offline-copy.md` (replace the photo bullet of "What a feature never does", describe `CachedPhoto`), `docs/architecture.md` (Photos and Offline copy), supersede notes in `specs/005-vaults-list-details/research.md` (R3, R4), `specs/010-contact-page-fields/research.md` (R6) and `specs/024-relationship-photos/spec.md` (User Story 2), and the code comments that say photos are never kept (`Vault.swift`, `VaultRepository.swift`, `OfflineSchema.swift`, `OfflineSchemaV6.swift`, `ProfileRepository.swift`, `Contact.swift`, `Dashboard.swift`, `ContactPage.swift`).
- [X] T018 [P] Add the entry to `docs/FEATURES.md` (feature-documentator skill).
- [ ] T019 Run `definition-of-done`: `xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` (80%), release build.
- [ ] T020 By hand on a simulator ([quickstart.md](quickstart.md)): photos offline after relaunch, no flash, no second download within an hour, log-out erases; Accessibility Inspector audit and VoiceOver on the screens touched (no change expected); run the `accessibility-reviewer` agent.

## Dependencies

T001 → T002 → T003/T004 → T005 → T006. Phase 1 blocks all. T007 → T008 → T009/T010. T011 → T012; T013 independent of T011; both after Phase 1. Phase 4 needs T004. T017/T018 any time after T004; T019 and T020 last.
Parallel: T003 with T004; T006 with T007; T009, T014 with their code; T017 with T018.

## Strategy

MVP: Phase 1 and User Story 1 (T001 to T010), shippable alone. Then User Story 2, then the privacy tests, which also guard Phase 1 and are run before the pull request.
