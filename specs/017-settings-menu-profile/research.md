# Research: Settings Menu and Profile Screen

Decisions taken while planning `specs/017-settings-menu-profile/spec.md`. Nothing is left open.

## R1. The menu: a panel from the left, drawn by the app

- **Decision**: `SettingsMenuView`, a stateless view laid over the whole signed-in app by `VaultsRoute`
  (a `ZStack` above its `NavigationStack`), shown while `AccountUiState.isMenuOpen` is true. It is 310 pt
  wide, or the screen's width less 80 pt when that is smaller, on `Color.groupedCard`, scrolling, with a
  dimmed layer (`Color.black.opacity(0.18)`, the design's scrim) over the rest. Closing it: tapping the
  dimmed layer (a `Button` labelled "Close the menu"), dragging the panel toward the left edge, and the
  VoiceOver escape gesture (`.accessibilityAction(.escape)`). The panel carries `.isModal` so VoiceOver
  stays in it, and focus goes to its header when it opens (`@AccessibilityFocusState`) and back to the
  account button when it closes. It slides in with `.move(edge: .leading)`; with Reduce Motion it fades
  (`.opacity`).
- **Rationale**: the person asked for the design's panel, and iOS has no system side menu. A `ZStack`
  overlay keeps the screen behind visible and dimmed as drawn, which a sheet or a full-screen cover
  cannot. The drag is never the only way to close it (Principle VII).
- **Alternatives considered**: a sheet from the bottom (the HIG default for a secondary screen) does
  not match the design; a `Menu` cannot hold the header, the groups and disabled items with their
  icons; a third-party drawer package breaks Principle I.

## R2. Where Profile lives: a settings space the menu switches to

- **Decision**: `AccountUiState` gains `page: SettingsPage?`: nil shows the vaults (today's
  `NavigationStack`, untouched), `.profile` shows `ProfileRoute` in its own `NavigationStack` in place
  of it. Profile's bar has the account button on the left (it opens the menu) and the title "Profile",
  as in the design. When the menu is opened from a settings page it starts with a "Back to your vaults"
  row (the web's wording), which sets `page` back to nil. The vaults' navigation path is kept while
  Profile shows, so coming back lands where the person was.
- **Rationale**: matches the design (the menu, not a Back button, is how one moves between settings
  pages) and the web (a settings area with "Back to your vaults"), and makes "the current item" of
  FR-005 meaningful. The switch is a value in the view model's state, so it is unit tested.
- **Alternatives considered**: pushing Profile on the vaults' stack gives a Back button where the
  design has the account button, and no place to open the menu from Profile; a `fullScreenCover` hides
  the screen the menu dims and adds a second presentation to dismiss.

## R3. Disabled items

- **Decision**: the 16 items with no screen are drawn with `.disabled(true)`, in `Color.groupedMuted`
  and the icon at the same colour, with `.accessibilityValue("Not available yet.")` (the web's
  "Not available yet.", French "Pas encore disponible."). The list of items is one static array
  (`SettingsItem.all`) with an `isAvailable` flag, so each later feature flips one flag.
- **Rationale**: chosen in the spec's clarifications; colour alone never says it (VoiceOver value, no
  chevron, not tappable).

## R4. The profile in the offline copy

- **Decision**: offline schema version 6 adds `CachedProfile`, one record per copy, with the five sync
  fields (`localID`, `serverID` = nil, `syncState`, `serverUpdatedAt` = the user's `updated_at`,
  `syncedAt`) and the person's attributes as JSON (`content`). `ProfileRepository.cached()` reads it,
  `profile()` asks `/api/v1/me` and replaces it. A lightweight stage V5 → V6. It is erased with the rest
  of the copy by `OfflineCopy.erase()`; no new erasure code.
- **Rationale**: Principle VIII asks every screen showing instance data to show the copy with its
  "Last updated" date and every record to carry sync fields. The `Session` (Keychain) already keeps the
  name and email but has no date and no sync fields, so it stays as it is (the session's identity) and
  is only updated after a change.
- **Alternatives considered**: keeping the whole profile in `Session` needs no migration but has no
  "Last updated" and mixes credentials with display data.

## R5. The person's photo: in memory only

- **Decision**: `ProfileRepository` fetches `links.photo` (96 px) and, for Profile, the 192 px variant
  (`/api/v1/me/photo/192`) through `SessionManager.authorizedImage`, and keeps the bytes in memory only,
  for the session that fetched them (same rule as `AvatarRepository`, `specs/005-vaults-list-details`
  research R3–R4). After an upload or removal it fetches again at once instead of waiting for the
  hour the instance allows: `MonicaClient` keeps no URL cache, so the new picture comes back. Offline,
  the initials show. The spec's User Story 6 is adjusted to say so.
- **Rationale**: photos never go on disk in this app; one rule for every photo.

## R6. Preparing a picked picture

- **Decision**: `PhotosPicker` (images only) loads the item's data; a pure function
  `preparedPhoto(_ data: Data) -> Data?` (`Monica/Profile/PhotoPreparation.swift`) reads it with ImageIO,
  makes a JPEG at most 2048 px on the long side (`CGImageSourceCreateThumbnailAtIndex`, quality 0.85),
  and returns nil when it cannot read it or the result is still over 5 MB (5 × 1024 × 1024 bytes,
  `max:5120` on the instance). Nil shows "The photo must be under 5 MB.", or "This picture could not be
  read." when unreadable.
- **Rationale**: the library mostly gives HEIC, which the instance refuses (jpeg/png/webp only), and
  camera photos can exceed 5 MB; the instance crops to 192 px anyway. Unit tested with small generated
  images.
- **Alternatives considered**: sending the original fails on HEIC and large files; `UIImage`
  re-encoding decodes the full image in memory.

## R7. Passwords for the email change and the deletion

- **Decision**: the email change asks with a native `.alert` holding a `SecureField` ("Your password",
  "Enter it to confirm it is you."); the deletion asks in its sheet, as designed. The password lives in
  the view model's state only while the prompt is open; it is cleared when the request ends, whatever
  the outcome, and never logged or kept (`ProfileUiState` is not `CustomStringConvertible` with it;
  `ProfileRepository` takes it as a parameter and does not keep it). A 422 under `password` reopens the
  prompt with the instance's message.
- **Rationale**: the API needs the password in the request; an alert is the platform's password
  prompt.

## R8. After the account is deleted

- **Decision**: `SessionManager.accountDeleted()` ends the session locally (`endLocally(.accountDeleted)`:
  requests cancelled, Keychain session deleted, offline copy erased) without sending a revocation, since
  the instance already ended every token. `SignOutReason` gains `.accountDeleted`; the welcome screen
  then says "Your account has been deleted." (new string, French "Votre compte a été supprimé.").
- **Rationale**: one path for every session end (Principle VIII); a revocation would fail with 401 and
  be retried for nothing.

## R9. Errors

- **Decision**: `MonicaClient.Response.decoded()` maps 429 to a new `AuthError.tooManyAttempts`
  ("Too many attempts. Wait a minute, then try again."). Profile shows refusals under the field they name
  (`first_name`, `last_name`, `email`, `photo`, `password`), and `account` or a general message at the
  top of the group concerned; unreachable keeps what was typed and says the instance cannot be reached
  (`auth_error_unreachable`), as the contact edit screen does (`specs/014-contact-edit`).
- **Rationale**: same failure model as the existing edit screens; 429 is new to the app.

## R10. Who owns the shared profile

- **Decision**: `ProfileRepository` is created once in `MonicaApp` and given to `AccountViewModel` (the
  account button and the menu header) and `ProfileViewModel`. After a successful change,
  `ProfileViewModel` calls `onChanged`, and the route calls `account.reloadProfile()`, which reads the
  repository's last profile and photo; the repository also updates `Session.name`/`email` through
  `SessionManager.updatePerson(_:)`.
- **Rationale**: one source of truth (the repository), UDF kept (each view model exposes its own state),
  no observation of one view model by another.
