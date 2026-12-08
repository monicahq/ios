# Data Model: Settings Menu and Profile Screen

## Profile (domain value, `Monica/Data/Profile/Profile.swift`)

The signed-in person as `GET /api/v1/me` describes them. Extends what `Person` decodes today; `Person`
is kept for sign-in and replaced by `Profile` where the app needs more.

| Field | From | Notes |
|---|---|---|
| `firstName`, `lastName` | `first_name`, `last_name` | non-empty on the instance |
| `email` | `email` | lower case |
| `emailVerified` | `email_verified` | false after a change, until confirmed |
| `nameOrder` | `name_order` | `given_first` / `family_first` |
| `hasPhoto` | `has_photo` | |
| `hasPassword` | `has_password` | false: no email change or deletion in the app |
| `uploadsAvailable` | `uploads_available` | false: no "Choose a photo" |
| `hasSubscription` | `has_subscription` | true: deletion sheet adds the subscription line |
| `photoAddress` | `links.photo` | 96 px; nil without a photo |
| `updatedAt` | `updated_at` | seconds; the record's `serverUpdatedAt` |

Derived: `name` (in `nameOrder`), `initials` (existing `personInitials`).

## CachedProfile (offline copy, schema V6)

One record per copy. `localID: UUID` (unique), `serverID: String?` (nil), `syncState: SyncState`
(`.synced`), `serverUpdatedAt: Date?`, `syncedAt: Date`, `content: Data` (the `Profile` as JSON, without
the photo bytes). Replaced whole at each answer; erased by `OfflineCopy.erase()`.

## SettingsItem (`Monica/Account/SettingsItem.swift`)

`id` (enum `SettingsPage`-like key), `group` (`you`, `contactsAndTypes`, `possessions`, `account`),
`title` (String Catalog key), `symbol` (SF Symbol), `page: SettingsPage?` (nil = not available yet).
`SettingsItem.groups` is the static list in the web's order (spec FR-004). Only `profile` has a page.

`SettingsPage`: `enum { case profile }`.

## AccountUiState (changed, `Monica/Account/AccountUiState.swift`)

Adds to today's fields (`name`, `instanceURL`, `isConfirmingLogout`, `sheet`, `confirmSwitchTo`,
`message`):

- `email: String`, `photo: Data?` (96 px, memory only)
- `isMenuOpen: Bool`
- `page: SettingsPage?` — nil: the vaults show; `.profile`: Profile shows

Events (on `AccountViewModel`): `openMenu()`, `closeMenu()`, `open(_ page: SettingsPage)` (sets `page`,
closes the menu), `backToVaults()`, `reloadProfile()`, plus today's log-out and instance events.

## ProfileUiState (`Monica/Profile/ProfileUiState.swift`)

| Field | Meaning |
|---|---|
| `profile: Profile?` | last known; nil only before the first answer with no copy |
| `photo: Data?` | 192 px, memory only |
| `staleSince: Date?` | set when shown from the copy and the instance could not be reached |
| `loadError: AuthError?` | no copy and the load failed |
| `firstName`, `lastName`, `email` | what is typed |
| `fieldErrors: [ProfileField: String]` | `firstName`, `lastName`, `email`, `photo`, `password` |
| `running: Action?` | `.saveName`, `.uploadPhoto`, `.removePhoto`, `.changeEmail`, `.deleteAccount` |
| `failure: Failure?` | `(action, .offline / .refused(String) / .tooManyAttempts / .other(AuthError))` |
| `passwordPrompt: PasswordPrompt?` | `.email` or `.deletion`, with `password: String` (cleared after) |
| `isConfirmingPhotoRemoval: Bool` | "Remove it for good?" |
| `isDeleting: Bool` | the deletion sheet shows |
| `notice: Notice?` | `.nameSaved`, `.photoSaved`, `.photoRemoved`, `.emailSent(String)` — announced |
| `deleted: Bool` | true once the instance confirmed the deletion |

Derived (tested): `canSaveName` (changed, both trimmed non-empty, ≤ 255, not running, profile known),
`canSaveEmail` (changed, non-empty, ≤ 255, `hasPassword`), `canChoosePhoto` (`uploadsAvailable`, not
running), `canRemovePhoto` (`hasPhoto`), `canDelete` (`hasPassword`), `isOffline`.

### Transitions

- `load()`: copy → `profile` + `staleSince` at once; answer → `profile`, fields reset unless edited,
  `staleSince` nil; network failure with copy → `staleSince` = copy's date; without copy → `loadError`.
- `saveName()`: validate → `.saveName` → success: profile, notice, `onChanged`; 422 → `fieldErrors`;
  network → `failure(.offline)`.
- `pickPhoto(data)`: `preparedPhoto` nil → `fieldErrors[.photo]`; else `.uploadPhoto` → success: photo
  reloaded, notice; 404 → uploads not available (profile reloaded); 422 → `fieldErrors[.photo]`.
- `askRemovePhoto()` → confirm → `.removePhoto`.
- `askEmailChange()` → `passwordPrompt(.email)` → `confirmPassword()` → `.changeEmail` → success:
  `notice(.emailSent)`, prompt cleared; 422 `password` → prompt again with error; 422 `email` →
  `fieldErrors[.email]`, prompt cleared.
- `askDelete()` → `isDeleting` → `confirmDelete()` → `.deleteAccount` → 204: `deleted`, session ended
  by the repository; 422 `password` / `account` → shown in the sheet, sheet stays.
