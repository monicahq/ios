---
description: "Tasks for the settings menu and the Profile screen"
---

# Tasks: Settings Menu and Profile Screen

**Input**: Design documents from `specs/017-settings-menu-profile/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/monica-api.md, contracts/ui.md

**Tests**: Required by the constitution (Principle III): every view model, repository and non-UI type
gets Swift Testing tests in `MonicaTests` against `FakeMonica`, written in the same task group as the
code. No UI tests (Principle IV).

**Organization**: one phase per user story of spec.md. The offline copy of the profile is foundational
(every screen reads it); User Story 6 then checks its offline behaviour end to end.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 menu, US2 names, US3 photo, US4 email, US5 deletion, US6 offline

---

## Phase 1: Setup

- [X] T001 Create the folders `Monica/Profile/`, `Monica/Data/Profile/`, `MonicaTests/Profile/`, `MonicaTests/Data/Profile/`, then run `xcodegen generate` (no `project.yml` change needed: XcodeGen picks up every file under `Monica/` and `MonicaTests/`)

---

## Phase 2: Foundational (blocks every story)

- [X] T002 [P] Add `Profile` (fields per data-model.md `Profile.*`, decoded from the `/api/v1/me` body of contracts/monica-api.md §1, with `name` in `nameOrder` and `initials` via `personInitials`) and its `MeResource` decoding in `Monica/Data/Profile/Profile.swift`; tests in `MonicaTests/Data/Profile/ProfileTests.swift` (decoding with and without `links.photo`, family-first name, initials)
- [X] T003 [P] Add `AuthError.tooManyAttempts` with its message key `auth_error_too_many_attempts` in `Monica/Auth/AuthError.swift`, and map 429 to `.failed(.tooManyAttempts)` in `decoded()` in `Monica/Data/ApiError.swift` (research R9); test in the existing `ApiError` tests under `MonicaTests/Data/`
- [X] T004 Add offline schema V6 with `CachedProfile` (data-model.md `CachedProfile.*`: five sync fields + `content`), the `typealias OfflineSchema = OfflineSchemaV6`, `CachedProfile` alias, and the lightweight stage V5 → V6 in `Monica/Data/Offline/OfflineSchemaV6.swift` and `Monica/Data/Offline/OfflineSchema.swift` (research R4); tests in `MonicaTests/Offline/` that a V5 store opens as V6 and that `OfflineCopy.erase()` removes the profile
- [X] T005 Add `SessionManager.updatePerson(name:email:)` (built with the name and address only, so the session manager does not know `Profile`) (writes `name`/`email` to the Keychain session and `state`, only when they differ) in `Monica/Auth/SessionManager.swift`; tests in `MonicaTests/Auth/SessionManagerTests.swift`
- [X] T006 Add the `/api/v1/me` routes of contracts/monica-api.md §1–7 to the fake instance, with the person's state in memory (password `"secret"`) and switches to force 422 per field, 404 uploads, 429 and unreachable, in `Monica/Debug/FakeMonica+Profile.swift` (and route them from `Monica/Debug/FakeMonica.swift`, keeping today's sign-in `/me` behaviour)
- [X] T007 Create `ProfileRepository` (`@MainActor`, injected `SessionManager`, `OfflineCopy`, clock) with `cached() -> Cached<Profile>?`, `profile() async throws(ApiError) -> Profile` (reads `/me`, replaces `CachedProfile`, calls `updatePerson`), and the photo in memory: `photo(size:) async -> Data?` through `authorizedImage`, forgotten when the session's `copyOwner` changes (research R5), in `Monica/Data/Profile/ProfileRepository.swift`; tests in `MonicaTests/Data/Profile/ProfileRepositoryTests.swift` (read, copy kept and replaced, photo fetched and forgotten on another session, nil without a photo)
- [X] T008 Wire one `ProfileRepository` in `Monica/MonicaApp.swift` and pass it through `Monica/RootView.swift` to `AccountViewModel` and to a `makeProfile` factory for `VaultsRoute`

**Checkpoint**: the profile is read, kept offline and erased; no screen uses it yet.

---

## Phase 3: User Story 1 - Open the settings menu (P1) 🎯 MVP

**Goal**: the account button opens the left panel with who the person is, the 17 items (Profile enabled, others greyed), the instance and Log out; Profile can be chosen.

**Independent test**: from the list of vaults, open the menu, close it by the dimmed area, reopen it, log out (quickstart §1).

- [X] T009 [P] [US1] Add `SettingsPage` (`.profile`) and `SettingsItem` with the four groups, 17 items, String Catalog keys, SF Symbols of contracts/ui.md and `page` (nil = not available yet; data-model.md `SettingsItem.*`) in `Monica/Account/SettingsItem.swift`; tests in `MonicaTests/Account/SettingsItemTests.swift` (order of groups and items as the web, only Profile available)
- [X] T010 [US1] Extend `AccountUiState` with `email`, `photo`, `isMenuOpen`, `page` (data-model.md `AccountUiState.*`) in `Monica/Account/AccountUiState.swift`, and `AccountViewModel` with `openMenu()`, `closeMenu()`, `open(_:)`, `backToVaults()`, `reloadProfile()` (reads `ProfileRepository.cached()` and the 96 px photo), and `refresh()` now going through `ProfileRepository.profile()`, in `Monica/Account/AccountViewModel.swift`; tests in `MonicaTests/Account/AccountViewModelTests.swift` (each event, page kept/cleared, menu closed on open(page), profile and photo reloaded, today's log-out and instance tests still pass)
- [X] T011 [US1] Build the stateless `SettingsMenuView` per contracts/ui.md "Settings menu" (header, "Back to your vaults" only when `page != nil`, groups as headers, selected item, disabled items with value "Not available yet.", instance row, Log out, dimmed "Close the menu" button, drag to close, `.accessibilityAction(.escape)`, `.isModal`, focus handling, slide or fade with Reduce Motion), moving the log-out and instance-switch alerts and the instance sheet from `AccountSheetView`, with light/dark previews, in `Monica/Account/SettingsMenuView.swift`
- [X] T012 [US1] Delete `Monica/Account/AccountSheetView.swift`; in `Monica/Vaults/VaultsScreen.swift` (`VaultsRoute`) replace `isShowingAccount` and the sheet with the menu overlay driven by `account.state.isMenuOpen`, show the vaults `NavigationStack` when `page == nil` (path kept) and a placeholder for `.profile` until US2
- [X] T013 [P] [US1] Show the 96 px photo in the account button when there is one (else initials, else the symbol), with hint "Opens the settings menu.", in `Monica/Vaults/VaultTopBarView.swift` and the account button of `Monica/Vaults/VaultsScreen.swift`
- [X] T014 [US1] Add the menu strings (group titles, 17 item titles, "Back to your vaults", "Close the menu", "Not available yet.", "Opens the settings menu.", `auth_error_too_many_attempts`) in en and fr from `lang/en.json` / `lang/fr_FR.json` to `Monica/Resources/Localizable.xcstrings`; remove keys only `AccountSheetView` used

**Checkpoint**: the menu replaces the account sheet; nothing regresses (SC-008).

---

## Phase 4: User Story 2 - Read and change my name (P1)

**Goal**: Profile shows the names and saves them; the account button and menu follow.

**Independent test**: open Profile, change the first name, save, see it in the menu (quickstart §2–3).

- [X] T015 [US2] Add `ProfileRepository.saveName(firstName:lastName:) async throws(ApiError) -> Profile` (`PUT /me` per contracts/monica-api.md §2, replaces the copy, `updatePerson`) in `Monica/Data/Profile/ProfileRepository.swift`; tests in `MonicaTests/Data/Profile/ProfileRepositoryTests.swift` (success, 422 per field, unreachable)
- [X] T016 [US2] Create `ProfileUiState` with every field and derived value of data-model.md `ProfileUiState.*` (`canSaveName` checks trimmed non-empty and ≤ 255 per `ProfileUiState.firstName`/`lastName`) in `Monica/Profile/ProfileUiState.swift`
- [X] T017 [US2] Create `ProfileViewModel` (repository, `onChanged`) with `load()` (copy at once, then the instance; edited fields not overwritten), `change(_:to:)`, `saveName()` (validation, running, notice `.nameSaved`, `fieldErrors`, failures as research R9) in `Monica/Profile/ProfileViewModel.swift`; tests in `MonicaTests/Profile/ProfileViewModelTests.swift` (loading, copy then answer, no copy + error, edit, cannot save unchanged/empty/too long, saved, refused per field, offline keeps typing, session ended says nothing)
- [X] T018 [US2] Build `ProfileRoute` + stateless `ProfileScreen` per contracts/ui.md "Profile": bar with the account button and "Profile", photo/initials circle, Details group with fields, errors and "Save changes", Email address group showing the address (editing comes in US4), failures and announced notices, in `Monica/Profile/ProfileScreen.swift`, and previews (light/dark: loaded, saving, refused, offline) in `Monica/Profile/ProfileScreen+Previews.swift`
- [X] T019 [US2] Show `ProfileRoute` for `page == .profile` in `Monica/Vaults/VaultsScreen.swift`, with `onChanged` calling `account.reloadProfile()` and the account button calling `account.openMenu()`; enable Profile in the menu
- [X] T020 [US2] Add the Profile strings ("Profile", "Details", "First name", "Last name", "Save changes", "Email address", "Saved.", the empty/too-long field messages) in en and fr to `Monica/Resources/Localizable.xcstrings`

**Checkpoint**: MVP: menu + names, shippable alone.

---

## Phase 5: User Story 3 - Choose or remove my photo (P2)

**Goal**: put up, show and remove the person's photo.

**Independent test**: quickstart §4.

- [X] T021 [P] [US3] Add `preparedPhoto(_ data: Data) -> PreparedPhoto` (JPEG ≤ 2048 px, quality 0.85; `.tooLarge` over 5 × 1024 × 1024 bytes, `.unreadable`) per research R6 in `Monica/Profile/PhotoPreparation.swift`; tests with generated PNG/HEIC-like images in `MonicaTests/Profile/PhotoPreparationTests.swift`
- [X] T022 [US3] Add `uploadPhoto(_ jpeg: Data)` (multipart `photo`, contracts/monica-api.md §4) and `removePhoto()` (§5) to `ProfileRepository`, each refetching the photo at once (research R5) and replacing the copy, in `Monica/Data/Profile/ProfileRepository.swift`; tests (success, 404 → uploads unavailable, 422 under `photo`, removal idempotent)
- [X] T023 [US3] Add to `ProfileViewModel` `pickPhoto(_ data: Data)`, `askRemovePhoto()`, `confirmRemovePhoto()`, `cancelRemovePhoto()`, the 192 px photo in `load()`, notices `.photoSaved`/`.photoRemoved`, `canChoosePhoto`/`canRemovePhoto` per data-model.md `Profile.uploadsAvailable`/`Profile.hasPhoto`, in `Monica/Profile/ProfileViewModel.swift`; tests in `MonicaTests/Profile/ProfileViewModelTests.swift`
- [X] T024 [US3] Add to `ProfileScreen` the `PhotosPicker` "Choose a photo", "Remove the photo" with the "Remove it for good?" confirmation, the guidance or "Uploads are unavailable on this account for now." text and the photo error, and previews (with photo, uploads unavailable), in `Monica/Profile/ProfileScreen.swift` and `Monica/Profile/ProfileScreen+Previews.swift`
- [X] T025 [US3] Add the photo strings ("Profile photo", "Choose a photo", "Remove the photo", "Remove it for good?", guidance, "The photo must be under 5 MB.", "This picture could not be read.", "Uploads are unavailable on this account for now.", "Your photo has been updated.", "Your photo has been removed.") en and fr in `Monica/Resources/Localizable.xcstrings`

---

## Phase 6: User Story 4 - Change my email address (P2)

**Goal**: change the address after the password.

**Independent test**: quickstart §5.

- [X] T026 [US4] Add `changeEmail(_ email: String, password: String) async throws(ApiError) -> Profile` (contracts/monica-api.md §6; password not kept) to `Monica/Data/Profile/ProfileRepository.swift`; tests (success with `emailVerified` false, wrong password, email taken, 429)
- [X] T027 [US4] Add to `ProfileViewModel` the email field, `askEmailChange()`, `changePassword(_:)`, `confirmPassword()`, `cancelPasswordPrompt()`, notice `.emailSent`, password cleared after every outcome, `canSaveEmail` per data-model.md `ProfileUiState.email` and `Profile.hasPassword` (research R7), in `Monica/Profile/ProfileViewModel.swift`; tests in `MonicaTests/Profile/ProfileViewModelTests.swift` (prompt, wrong password re-prompts, email refused, too many attempts, no password = read only)
- [X] T028 [US4] Make the address editable in `ProfileScreen` with its help text, "Save this address", the password `.alert` with `SecureField`, the no-password text, and previews, in `Monica/Profile/ProfileScreen.swift` and `Monica/Profile/ProfileScreen+Previews.swift`
- [X] T029 [US4] Add the email strings (help text, "Save this address", "Your password", "Enter it to confirm it is you.", "That is not the right password.", "We sent a message to %@ to confirm it.", the no-password message) en and fr in `Monica/Resources/Localizable.xcstrings`

---

## Phase 7: User Story 5 - Delete my account (P2)

**Goal**: delete the account with the password, then the welcome screen.

**Independent test**: quickstart §7 on a throwaway account.

- [X] T030 [US5] Add `SignOutReason.accountDeleted` and `SessionManager.accountDeleted()` (`endLocally(.accountDeleted)`, no revocation; research R8) in `Monica/Auth/SessionManager.swift`, and the welcome message for it in `Monica/Welcome/WelcomeViewModel.swift`; tests in `MonicaTests/Auth/SessionManagerTests.swift` (copy erased, no revocation sent) and `MonicaTests/Welcome/`
- [X] T031 [US5] Add `deleteAccount(password:) async throws(ApiError)` (contracts/monica-api.md §7: JSON body, 204 → `sessionManager.accountDeleted()`) to `Monica/Data/Profile/ProfileRepository.swift`; tests (204 ends the session, wrong password, 422 `account`, 429, unreachable)
- [X] T032 [US5] Add to `ProfileViewModel` `askDelete()`, `changeDeletionPassword(_:)`, `confirmDelete()`, `cancelDelete()`, `deleted`, errors kept in the sheet, `canDelete` per data-model.md `Profile.hasPassword`, the subscription line per `Profile.hasSubscription`, in `Monica/Profile/ProfileViewModel.swift`; tests in `MonicaTests/Profile/ProfileViewModelTests.swift`
- [X] T033 [US5] Build the stateless `DeleteAccountSheetView` per contracts/ui.md "Delete your account" (detents, not dismissible while deleting) with previews, in `Monica/Profile/DeleteAccountSheetView.swift`, and present it from `ProfileScreen` with the "Delete your account" group (or the no-password text) in `Monica/Profile/ProfileScreen.swift`
- [X] T034 [US5] Add the deletion strings ("Delete your account", the group warning, "Delete your account?", the sheet warning, the subscription line from the web, "Delete my account", "Cancel", "Your account has been deleted.") en and fr in `Monica/Resources/Localizable.xcstrings`

---

## Phase 8: User Story 6 - Read my profile offline (P2)

**Goal**: menu and Profile readable offline with "Not up to date".

**Independent test**: quickstart §6.

- [X] T035 [US6] Show `StaleNoticeView` on Profile when `staleSince` is set, and make every write refused offline say the instance cannot be reached, in `Monica/Profile/ProfileScreen.swift`; add a journey test in `MonicaTests/Profile/ProfileViewModelTests.swift` chaining: load online → offline relaunch shows the copy with its date → save refused → session end erases the copy (T004)
- [X] T036 [US6] Make `AccountViewModel` show the cached name and email at once from `ProfileRepository.cached()` at init, offline included, with a test in `MonicaTests/Account/AccountViewModelTests.swift`

---

## Phase 9: Polish

- [X] T037 [P] Run `LocalizationParityTests` and check every new key has en and fr in `Monica/Resources/Localizable.xcstrings`
- [X] T038 [P] Update `docs/FEATURES.md` (feature-documentator skill) and `README.md`/`docs/` if they mention the account sheet
- [X] T039 Run the `accessibility-reviewer` agent on the diff and fix its findings in `Monica/Account/SettingsMenuView.swift`, `Monica/Profile/ProfileScreen.swift`, `Monica/Profile/DeleteAccountSheetView.swift`
- [ ] T040 Run the definition of done (`xcodegen generate && swiftformat . && swiftlint --strict`, unit tests, `scripts/check-coverage.sh` ≥ 80 %), then the manual checks of `specs/017-settings-menu-profile/quickstart.md` on the iPhone 17 simulator, with screenshots (take-screenshot skill) of the menu, Profile and the deletion sheet

---

## Dependencies & Execution Order

- Setup (T001) → Foundational (T002–T008) → stories.
- US1 (T009–T014) first: it holds the page switch every other story shows in.
- US2 (T015–T020) after US1: it creates `ProfileUiState`, `ProfileViewModel` and `ProfileScreen`, which US3–US6 extend.
- US3, US4, US5 each depend on US2 only; they touch the same view model and screen files, so run them one after another (no [P] between them), in any order.
- US6 after US2 (needs Profile); best last so its journey covers every write.
- Polish after the stories wanted.

## Parallel Opportunities

- Foundational: T002 and T003 together; T004–T006 then T007.
- US1: T009 and T013 alongside T010.
- US3: T021 (pure function) alongside T022.
- Polish: T037 and T038 together.

## Implementation Strategy

- **MVP**: Phases 1–4 (menu + names): the menu replaces the account sheet and the first settings screen works.
- Then US3 (photo), US4 (email), US5 (deletion), each a separate commit that leaves the app working, then US6 and Polish.
- One branch (`2026-12-08-contact-menu-profile`), one pull request; commits in Conventional Commits per story.
