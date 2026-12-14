---
description: "Tasks for Photos of related people"
---

# Tasks: Photos of related people in the relationships of a contact

**Tests**: Swift Testing, written with the code. No UI tests.

## Phase 1: User Story 1 - See the photo of a related person (P1)

- [X] T001 [US1] Read `avatar` of each side in `Monica/Data/ContactPage/ContactPageResource.swift` (`RelationshipSide`) and keep its presence, for a person who is not partial, as `Related.hasPhoto` in `Monica/Data/ContactPage/ContactPage.swift`; a copy written before reads back `false`.
- [X] T002 [US1] Add `ContactUiState.face(of:)` and `relatedAddresses` in `Monica/ContactPage/ContactUiState.swift`: an address only from the instance's answer, online, for a person with a photo.
- [X] T003 [US1] Load those photos in `ContactViewModel.loadAvatars` and re-run the task when they change (`ContactScreen.swift`).
- [X] T004 [US1] Draw the photo in `RelatedRowView` (`ContactRowViews.swift`) from `RelationshipsView` and the Immediate family block of `ContactOverviewView`.
- [X] T005 [P] [US1] Make the fake instance send `avatar` (`FakeMonica+ContactPage.swift`, `FakeMonica+ContactSheets.swift`).
- [X] T006 [P] [US1] Tests: decoding (`ContactPageDecodingTests`), state (`ContactUiStateTests`), view model (`ContactViewModelTests`: photo asked once, failure keeps initials).

## Phase 2: User Story 2 - Photos stay off the offline copy (P2)

- [X] T007 [US2] Test offline: initials from the copy, no address (`ContactViewModelTests`, `ContactUiStateTests`).

## Phase 3: Polish

- [X] T008 Add the feature to `docs/FEATURES.md`.
- [ ] T009 Run `xcodegen generate && swiftformat . && swiftlint --strict`, the unit tests and `scripts/check-coverage.sh` (needs Xcode: not available on the machine used so far; CI runs them).
- [ ] T010 By hand on a simulator against an instance with monicahq/monica#8262: photo, no photo, partial, offline, VoiceOver, largest text size.
