# Research: Vault Dashboard

Every decision below was checked against Monica `origin/main` at `c4b0aa05f` (PR #8114, contacts
sorted by `last-viewed`), its API docs (`resources/docs/api/06-contacts.php`, `20-reminders.php`,
`22-life-events.php`) and the web dashboard (`app/ViewModels/Vaults/VaultDashboardViewModel.php`,
`VaultDashboardAttention.php`, `resources/views/app/vaults/show.blade.php`).

## R1. One request per section, all four in parallel

- **Decision**: each section is one `GET`, sized to the rows shown, its count read from `meta.total`:

  | Section | Request | Count |
  |---|---|---|
  | Timeline | `/api/v1/vaults/{v}/life-events?slice=past&per_page=3` | `meta.total` |
  | Needs your attention | `/api/v1/vaults/{v}/reminder-occurrences?per_page=3` | `meta.total` |
  | Favourite people | `/api/v1/vaults/{v}/contacts?filter=favourites&sort=name&per_page=3` | `meta.total` |
  | Recently viewed | `/api/v1/vaults/{v}/contacts?sort=last-viewed&direction=desc&per_page=5` | rows kept |

  The view model starts the four with `async let`, plus the vault itself (`GET /api/v1/vaults/{v}`,
  already in `VaultRepository`) for the top bar.
- **Rationale**: the instance computes every list and count (FR-009). `reminder-occurrences` without
  a category answers "overdue, today and upcoming together, earliest first, as the vault dashboard
  lists them", with `days` defaulting to 7: exactly "Needs your attention". `slice=past` is "every
  life event before today, the most recent first". Five requests stay well under the API's 60 a
  minute.
- **Alternatives considered**: `life-event-slices` for the vault-wide total (one more request for a
  number nobody asked to differ from the rows shown; the spec now counts the past slice);
  `?filter=favourites` without `sort` (the default is already `name`, but saying it keeps the
  contract explicit); a dashboard endpoint in Monica (none exists; four public endpoints already
  answer exactly what the web shows, so none is needed).

## R2. Recently viewed: keep only people actually viewed

- **Decision**: ask for five sorted by `last-viewed`, `desc`, and drop rows whose
  `last_consulted_at` is null. The count is the number kept.
- **Rationale**: the API puts contacts never viewed "at the end whichever direction is asked for",
  so a vault with two viewed contacts answers those two then three never viewed. Dropping nulls is
  reading the answer, not computing a rule: the web lists `whereNotNull('last_consulted_at')`, limit
  5, and its count is `count($this->recentlyViewed())`.
- **Older instance**: before PR #8114 an unknown `sort` answers 422. A 422 on this request makes the
  section `unavailable`, and the screen leaves it out (spec edge case). Any other failure is a normal
  section failure (R6).

## R3. Faces: contact photos through the existing `AvatarRepository`

- **Decision**: a contact row of Favourite people or Recently viewed has a photo when its `avatar`
  attribute is not null. The app then asks `AvatarRepository` for
  `{instance}/api/v1/vaults/{v}/contacts/{c}/avatar`, the route the vault cards' faces already use.
  Otherwise, and always offline, it shows initials. Needs your attention rows show the subject's
  initials and no photo: an occurrence's `subject` has no avatar attribute, and asking for every
  subject's photo would mostly answer 404.
- **Rationale**: `avatar.url` in the contact resource is "served to somebody signed in rather than to
  a key. With a key, fetch the small picture through Get the picture of a contact". The address is
  built from the instance base, so `MonicaClient` attaches the token, and the photo is kept in memory
  only, as FR-010 asks.
- **Faces drawn by `FaceView`** (`Monica/Vaults/VaultCardView.swift`), moved to its own file
  `Monica/Contacts/FaceView.swift`, since a second screen now uses it (principle I: two consumers).

## R4. The offline copy: one row per section, entries as JSON

- **Decision**: schema version 3 adds one model, `CachedDashboardSection`, with a lightweight stage
  from V2. Each row holds one section of one vault: `vaultID`, `kind`, `count`, `entries: Data` (the
  section's rows, JSON-encoded), and the five sync fields every record carries (`localID`,
  `serverID`, `syncState`, `serverUpdatedAt`, `syncedAt`). `syncedAt` is the section's "last updated".
- **Rationale**:
  - One row per section makes FR-018 trivial: a section answered replaces its row; one that failed
    keeps its row.
  - The entries are snapshots of server-computed lists (the three latest, the next seven days), not
    records the person edits from this screen. Storing them as `Data` keeps the schema still when an
    entry gains a field (decoding is tolerant of missing optionals), so a later change to what a row
    shows needs no new schema version.
  - When offline writing arrives, life events, reminders and contacts get models of their own in
    their own features (contacts list, timeline). The dashboard will then be read from those, and
    this cache dropped in a schema stage.
- **Erasure**: unchanged. The rows live in the same store, which `SessionManager` erases at every
  session end and `OfflineCopy` after 30 days. A 404 for the vault deletes its sections too.
- **Alternatives considered**: four models (timeline, attention, person rows) with sync fields each
  (four models and a migration for rows that are never edited); `Codable` arrays per kind on one
  model as V2 does for faces (three optional arrays, each a schema change when a row grows); a JSON
  file beside the store (outside the encrypted, erased store, so against principle VIII).

## R5. Relative days are computed when shown

- **Decision**: a new pure function `relativeDay(_ day: Day, today: Day, locale:)` in
  `Monica/Offline/RelativeTime.swift` gives "today", "yesterday", "in 8 days", "3 days ago",
  "2 weeks ago", from `RelativeDateTimeFormatter` with `dateTimeStyle = .named` fed a day
  difference. `Day` is a year-month-day value parsed from the API's `Y-m-d` strings. Today is the
  phone's calendar day when shown. Recently viewed (a timestamp) uses the same function on the
  timestamp's day in the phone's time zone, which gives the web's "Today", "Yesterday", "3 days ago".
  A life event whose `date_precision` is `month` shows the month and year ("March 2024"), `year` or
  `decade` the year, `unknown` nothing, formatted with `Date.FormatStyle`.
- **Rationale**: FR-019 asks for relative times against now, also from the copy, so the copy keeps
  days and timestamps, never wording. A day difference avoids the "23 hours ago" a time difference
  would give across midnight.
- **Alternatives considered**: reuse `relativeTime` (timestamps, minutes, "now": wrong unit for
  days).

## R6. Each section loads, fails and goes stale on its own

- **Decision**: `DashboardUiState.sections` holds one `SectionState` per kind:
  `loading`, `loaded(DashboardSection, staleSince: Date?)`, `failed(AuthError)`, `unavailable`.
  On `load()`: every section shows its copy at once (stale date kept from the screen, as
  `VaultViewModel` does), then the instance's answers replace them one by one. On failure, a section
  with a copy shows it with `staleSince = syncedAt`; without one, it shows `failed` with "Try again"
  (which reloads only that section). The screen shows one "Not up to date" notice with the oldest
  `staleSince` of the sections shown.
- **Session ends** (`sessionEnded`, `sessionExpired`, `cancelled`) change nothing, as in
  `VaultViewModel`: the root view leaves for the welcome screen.
- **Rationale**: spec edge case "one failing section never blanks the screen", FR-017, FR-018.

## R7. Folding lives in the view model

- **Decision**: `DashboardUiState.folded: Set<DashboardSectionKind>`, toggled by
  `toggle(_ kind:)`, empty at every opening. The screen animates with
  `.animation(reduceMotion ? nil : .snappy)` and sets `accessibilityValue` to expanded/collapsed,
  plus the button trait.
- **Rationale**: principle IV: what shows is decided in the view model and tested there. Not
  remembered between visits (spec assumption).

## R8. The vault menu is a native `Menu`

- **Decision**: the vault's name in the top bar is a SwiftUI `Menu`. Inside: a `Picker` in
  `.inline` style over the vaults (each item a title, the name, and a subtitle, "25 contacts ·
  Default"), which draws the system checkmark and tells VoiceOver which is selected, then a `Section`
  with "All my vaults". The vaults come from `VaultRepository.cachedVaults()`: the list was answered
  just before the vault was opened, and the copy works offline (FR-014). With no copy, the menu lists
  the current vault only.
- **Choosing a vault** replaces the last element of the navigation path, so Back still leads to the
  list; "All my vaults" empties the path.
- **Rationale**: the design's menu is the iOS 26 context menu (glass, checkmark on the left). The
  native one gets glass, Dynamic Type, VoiceOver, Switch Control and keyboard for free. A native menu
  item cannot draw the vault's coloured tile; the name, subtitle and checkmark carry the meaning.
- **Alternatives considered**: a custom popover drawn like the design (focus trapping, dismissal and
  accessibility to rebuild by hand for one coloured square).

## R9. A custom floating tab bar, not `TabView`, while only one tab works

- **Decision**: the bottom bar is a plain `HStack` of four buttons inside a floating capsule
  (`floatingCapsule()`, a new modifier in `Theme/FloatingStyles.swift` with the three looks of R8 in
  `specs/003-vaults-list/research.md`: glass, material, solid), with a round "Add contact" button
  beside it (`floatingCircle()`). Dashboard is selected (`.isSelected`); People, Things, Knowledge and
  Add contact are `.disabled(true)`, which dims them and makes VoiceOver say "dimmed". The bar has
  the `.isTabBar` trait. The search button is a disabled `floatingCircle()` button.
- **Rationale**: `TabView` cannot show a tab that cannot be chosen, and its add button would be a
  fake tab. With a single working destination there is nothing to switch. When People ships, the
  screen moves to `TabView` (iOS 26's floating tab bar with a bottom accessory), and that feature's
  plan records it.
- **Contrast**: disabled controls are exempt from WCAG 1.4.3 and 1.4.11. Enabled text on the glass
  uses `Color.ink` and keeps 4.5:1, with the solid look under Reduce Transparency and Increase
  Contrast.

## R10. Navigation and the existing screen

- **Decision**: `VaultScreen`, `VaultUiState` and `VaultViewModel` become `DashboardScreen`,
  `DashboardUiState` and `DashboardViewModel` (files renamed, tests moved). The vault's `notFound`
  and `failed` states stay as they are for the vault itself. The screen hides the navigation bar, as
  `VaultsScreen` does, and draws its own floating top bar. The account sheet is presented by
  `VaultsRoute`, which already owns it: the dashboard gets an `onAccount` closure.
- **Rationale**: one screen per destination; no second sheet owner.

## R11. Section icons and colours

- **Decision**: SF Symbols in a rounded square tinted with a `VaultColour` at low opacity, as the
  design's identity tints: Timeline `calendar` (blue), Needs your attention `bell` (rust), Favourite
  people `star.fill` (ochre), Recently viewed `clock` (teal). Rows: life events `calendar` in a
  circle, reminder rows about a group or record `bell`, people `FaceView`. Tabs: `house`,
  `person.2`, `key`, `book`; add `plus`; search `magnifyingglass`.
- **Rationale**: the design's icons come from the web's icon set; SF Symbols are their native
  equivalents, and icons are decorative (hidden from VoiceOver), so their exact shape carries no
  meaning.

## R12. The fake instance

- **Decision**: `FakeMonica` gains the three routes, answering from settings (life events, reminder
  dates, contacts with `is_favourite` and `last_consulted_at`), honouring `slice`, `filter`, `sort`,
  `direction` and `per_page`, and a switch to answer 422 to `sort=last-viewed` (older instance) or to
  fail one route (partial failure). Its "Personal" sample vault (`threeVaults`, used by the debug
  build) gets life events, reminder dates, favourites and viewed contacts matching the design, so the
  screen can be checked by hand without an instance.
