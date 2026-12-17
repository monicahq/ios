# Research: Vault Card Details

Every decision below was taken by reading the app's code (`Data/Vaults`, `Data/Offline`, `Auth`,
`Vaults`, `Offline`), the Android implementation of the same feature (monicahq/android #13,
`specs/005-vaults-list-details`) and Monica's `origin/main` after PR #8062
(`specs/167-vault-card-api/contracts/api.md`). No question was left open.

## R1. Asking for the web order

- **Decision**: `VaultRepository.vaults()` adds `sort=recent` to every page request:
  `/api/v1/vaults?sort=recent&page=N&per_page=100`. The offline copy keeps the answer's order in
  `CachedVault.position`, as today, so it reads back in the same order with no change.
- **Rationale**: the instance computes the order (last visit first, never opened last, then
  position), so the app and the web cannot disagree (FR-001, FR-008). Paging stays stable because
  the instance's order ends on position and id.
- **Older instance**: before #8062 `VaultController::index` read only `per_page` and ignored other
  parameters, so it answers in position order and the list works as today (FR-016).
- **Alternatives considered**: sorting on the phone by `last_visited_at` (duplicates the instance's
  rule and its tie-breaks; rejected by FR-008 and the constitution's "no re-implemented rule").

## R2. Reading the new attributes

- **Decision**: `VaultAttributes` gains three optionals: `lastVisitedAt: TimeInterval?`
  (`last_visited_at`), `faces: [FaceAttributes]?` (`faces`) and `upcomingReminderCount: Int?`
  (`upcoming_reminder_count`). `Vault` gains `lastVisitedAt: Date?`, `faces: [Face]?` and
  `upcomingReminderCount: Int?`. A face whose `avatar_url` is not a valid URL keeps `avatarURL = nil`.
- **Rationale**: `nil` means "the instance did not say" (older instance), which is how the card knows
  to leave a detail out (FR-016). An instance that says "never opened" also sends
  `last_visited_at: null`, so the field alone cannot tell the two apart: the presence of `faces`
  (always an array on a new instance, `[]` when empty) is the marker, as on Android. See R6.
- **Alternatives considered**: a "details supported" flag read from the instance's version (an extra
  call or a version table for one screen; rejected as not simple).

## R3. Fetching a photo with the session

- **Decision**: `SessionManager` gains `authorizedImage(at address: URL) async throws(AuthError) ->
  MonicaClient.Response`. It refuses, without any request, an address that is not under the signed-in
  instance's address (`throw .unexpectedAnswer`), so the token never leaves the instance and a
  foreign 401 can never end the session. Otherwise it goes through the same path as `authorized`
  (renewal before expiry, one renewal and retry on 401, session ended on a second 401, `cancelled`
  when the session changed meanwhile, contact recorded), with `Accept: image/*`. To share that path,
  `authorized` and `authorizedImage` call one private function taking a URL and an `accept` value;
  `MonicaClient.send` gains an `accept` parameter defaulting to `application/json`.
- **Rationale**: `avatar_url` answers only to the bearer token (contract: 401 without it), so
  `AsyncImage` cannot load it. Putting the request next to `authorized` reuses the origin rule,
  renewal and the session's generation check instead of copying them. `MonicaClient` already has no
  URL cache, no cookies and follows no redirect, so nothing is written to disk (FR-011a).
- **Alternatives considered**: `AsyncImage` or a third-party image loader with a token-adding
  `URLSession` (a second place that adds credentials, and a disk cache to switch off; rejected by
  principle I and FR-011a); building the address from vault and contact ids (the instance already
  gives it, and may change its shape).

## R4. Where photos live: memory only

> Superseded by `specs/025-offline-photos`: photos are now also kept in the offline copy.

- **Decision**: a new `Data/Contacts/AvatarRepository` (`@MainActor final class`) returns a photo's
  bytes for an address. It keeps what it fetched in a dictionary in memory, keyed by address, for at
  most one hour (the instance's `max-age=3600`), up to 200 entries (the oldest dropped first), and
  empties itself when the session owner (`Session.copyOwner`) differs from the one it filled for, or
  when there is no session. A 404, a refusal, a failure or bytes that are not an image are not kept:
  the face shows initials and the next list shown tries again. It is created once in `MonicaApp`,
  like `VaultRepository`.
- **Rationale**: the clarification keeps photos off the phone, so session-end erasure has nothing new
  to cover on disk, and the owner check means a new session never sees the previous one's photos
  (FR-011a). The memory cache keeps a reload, or coming back to the list, from fetching the same
  photos again (FR-010). 200 thumbnails of 96 px (a few kilobytes each) stay under a megabyte.
- **Folder**: a face is a contact, so its photo belongs to the contact data, the first file of
  `Data/Contacts/` (one folder per kind of data, `docs/architecture.md`).
- **Validation**: the repository stays free of UIKit: it keeps any 200 answer whose `Content-Type`
  starts with `image/`, and the view falls back to initials when the bytes do not decode.
- **Alternatives considered**: keeping photos in the offline copy (rejected in clarification); no cache
  (each pull to refresh would fetch up to 400 images); `NSCache` (no expiry, and a class wrapper for
  `Data`; a dictionary is simpler and testable).

## R5. Who loads photos, and how the screen gets them

- **Decision**: `VaultsUiState` gains `avatars: [URL: Data]` and a derived `faceAddresses: [URL]`
  (addresses of the faces shown, in order, without duplicates). `VaultsViewModel` gains
  `loadAvatars()`, which asks `AvatarRepository` for every address in `faceAddresses` not in `avatars`
  yet, in a task group, and adds each photo to `avatars` as it arrives. `VaultsRoute` runs it with
  `.task(id: viewModel.state.faceAddresses) { await viewModel.loadAvatars() }`.
- **Rationale**: the state stays one value (principle II) and the view model is tested with the fake
  instance serving bytes. `.task(id:)` starts the loads when the faces shown change (copy, then
  answer), cancels them when the list disappears, and keeps pull to refresh from waiting for photos
  (SC-002: photos arrive after the cards). `URLSession` already limits connections per host.
- **Offline copy**: faces from the copy have no address (R7), so offline nothing is requested and
  every face shows initials, as clarified.
- **Drawing**: `FaceView` decodes the bytes with `UIImage(data:)` and shows them clipped to a circle;
  no bytes, or bytes that do not decode, show initials (`personInitials`) or the `person.fill` symbol.
  Decoding a 96 px thumbnail is cheap enough for a view body, and keeps UIKit out of the view model.
- **Alternatives considered**: a face view fetching its own image (state outside the view model, not
  unit testable); `load()` awaiting the photos (pull to refresh would spin until every photo arrived).

## R6. What a card shows: one pure function

- **Decision**: a new `Vaults/VaultCard.swift` holds `struct VaultCard` built by
  `VaultCard(vault:now:locale:)`: the opened line (nil, "Opened 3 days ago" or "Not opened yet"), the
  faces to draw (0 to 4), "and N more" (nil or N), whether to say "Nobody in it yet", the dates count
  (nil or a number) and the spoken label. `VaultCardView` only draws it. When `vault.faces` is nil
  (older instance, or a copy written before the upgrade) the card is today's card: name, contacts
  line, badge, nothing else.
- **Layout** (current instance), as the design frame "iOS · With vaults" and the web card:
  1. square, name and badge as today; under the name, the opened line in place of the contacts line;
  2. a row of up to four overlapping 32 pt circles (`@ScaledMetric`), then "and N more"; or "Nobody
     in it yet" when `faces` is empty; at accessibility text sizes the text goes under the faces;
  3. a hairline, then the count in a large figure with "Dates this month" under it; left out when
     the count is nil.
- **"And N more"**: `contactCount - 4` when positive, as the web computes it (`Vault::FACES_SHOWN`),
  even though faces skip partial and archived contacts: the app follows the web exactly.
- **Spoken label** (FR-013): `<name>, <opened line>, <Default vault>, <N contacts>, <N dates this
  month>`, leaving out what is not shown; set with `.accessibilityLabel` on the card's button, whose
  children are combined, so faces are never read one by one.
- **Rationale**: the decisions a reviewer cares about are unit tested (principle IV), as Android's
  `VaultCard.kt`; the view stays a drawing.
- **Alternatives considered**: computing these in the view (not testable); in the view model (the
  opened line must follow now when drawn, FR-012, and the locale belongs to the view).

## R7. Offline copy: schema version 2, lightweight migration

- **Decision**: `OfflineSchema.swift` adds `OfflineSchemaV2` (version 2.0.0) whose `CachedVault`
  adds three optional properties: `lastVisitedAt: Date?`, `upcomingReminderCount: Int?` and
  `faces: [CachedFace]?`, where `CachedFace` is a `Codable` struct `{ id, name }` without the photo
  address. `CopyInfo` and `Freshness` are unchanged and reused from V1. `OfflineMigrationPlan` lists
  `[V1, V2]` with one `MigrationStage.lightweight(fromVersion: V1, toVersion: V2)`; the typealiases
  and `OfflineCopy` move to V2. V1 stays in the file, frozen.
- **Rationale**: the schema file's own rule ("once a store has shipped, add a new schema version and a
  migration stage") and FR-012a. Adding optional properties is what lightweight migration handles
  without code. A row copied before the upgrade reads back with the three properties nil, which draws
  today's card until the next answer: never a wrong value. Faces are read and written only with their
  vault and never queried, so a `Codable` array on the row is the simplest correct storage; a
  `CachedFace` model would need its own five sync fields and a relationship for no gain.
- **If migration ever fails** (a store that cannot be opened): `OfflineCopy` already erases and
  recreates it, so the app opens with no copy rather than crashing.
- **Why not the address**: the clarification keeps photos off the phone. The address alone is not a
  photo, but without it a stale copy cannot trigger requests, and offline it would be useless anyway.
- **Alternatives considered**: changing V1 in place (the stored model no longer matches its version:
  the store fails to open and is erased, losing the copy at every upgrade); a separate faces model
  (more code, same behaviour).

## R8. Relative time

- **Decision**: move the formatter out of `staleNoticeText` into `Offline/RelativeTime.swift`:
  `relativeTime(_ date: Date, now: Date, locale: Locale) -> String`, with `unitsStyle = .full` and
  `dateTimeStyle = .named`, a date in the future or less than a minute ago giving "now". The stale
  notice and the opened line ("Opened %@" / "Ouvert %@") both use it. The private `bundle(for:)` of
  `StaleNotice.swift` moves there too as `localizedBundle(for:)`, for the card's spoken label.
- **Rationale**: one formatter, locale-correct, already tested; the edge case "visit in the future"
  says "Opened now" / "Ouvert maintenant" (FR-002, Edge Cases). `.named` also gives "yesterday",
  which reads better on both lines; the stale notice tests are updated for it.
- **Time source**: `VaultsScreen` takes `now: Date` (the route passes `.now`, previews a fixed date),
  so the opened line is computed when drawn, including from the copy (FR-012).
- **Alternatives considered**: a second formatter only for the card (two wordings of the same idea).

## R9. Wording

From Monica's `lang/en.json` and `lang/fr.json`, same keys as the Android app:

| Key | English | French |
|---|---|---|
| `vault_opened` | Opened %@ | Ouvert %@ |
| `vault_not_opened` | Not opened yet | Pas encore ouvert |
| `vault_nobody_yet` | Nobody in it yet | Personne dedans pour l’instant |
| `vault_more_faces %lld` (plural) | and %lld more | et %lld de plus |
| `vault_dates_this_month` | Dates this month | Dates ce mois-ci |
| `vault_dates_this_month_spoken %lld` (plural) | %lld date this month / %lld dates this month | %lld date ce mois-ci / %lld dates ce mois-ci |

The spoken plural is new (the web shows a number above a caption, which VoiceOver would read as "2,
Dates this month"); it follows the web's words. `LocalizationParityTests` already fails on a key
missing in one language.

## R10. Contrast

- **Decision**: initials in `Color.ink` on `Color.hairline` (the pair the default badge already uses,
  above 4.5:1 in light and dark); each circle ringed in `Color.hairlineStrong` for the 3:1 outline
  (FR-015), measured against `Color.groupedCard` in light and dark during implementation.
  **Measured**: `hairlineStrong` gives only 1.48:1 (light) and 1.93:1 (dark), so a `FaceOutline`
  colour set was added: `#85858E` on white, 3.66:1; `#7A8599` on `#1E293B`, 3.93:1. Initials (`ink`
  on `hairline`) measure 15.68:1 and 9.90:1. Counts and
  captions use `Color.ink` and `Color.groupedMuted`, both measured at 4.5:1 on the card.
- **Alternatives considered**: each face tinted from its name (colour carries no meaning here and
  would need eight more measured pairs).

## R11. The fake instance

- **Decision**: `Debug/FakeMonica` gains, per vault, `lastVisitedAt`, `faces` and
  `upcomingReminderCount` (with a setting to leave them out, as an older instance), records the `sort`
  parameter and answers vaults in the instance's `recent` order when asked, serves
  `GET /api/v1/vaults/{v}/contacts/{c}/avatar` from a dictionary of bytes (404 otherwise), and
  `Answer` gains `.data(Int, Data, contentType: String)`.
- **Rationale**: repository and view model tests run against the fake instance (`docs/testing.md`);
  the fake answers as the contract does.
