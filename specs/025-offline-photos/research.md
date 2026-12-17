# Research: Photos readable without a connection

## R1. Where photos live

**Decision**: a `CachedPhoto` SwiftData model in the existing offline store, schema version 9 added
with a lightweight stage (a new model only); versions 1 to 8 stay frozen. `OfflineMigrationTests`-style
test opens a version 8 store.
**Rationale**: the copy is already protected, never backed up, per owner and erased as one folder;
`downloads` shows files are allowed beside it, but rows give the cap and ordering queries for free.
Android does the same (table `photos`).
**Alternatives**: files in `downloads` (needs a second index and its own cap code); Keychain or
`UserDefaults` (forbidden by the contract); `Data` blobs inside existing rows (duplicates the same
photo across rows, large rows to read for lists).

## R2. Photo addresses: nothing to add to existing rows

**Decision**: no column or field is added to `CachedContact`, `CachedProfile`, `CachedVault` or the
JSON parts. Addresses are rebuilt offline exactly as online: a contact's face from
`PersonEntry.face` (vault id, contact id, `hasPhoto`, instance base); the own photo from
`/api/v1/me/photo/{96|192}` and `hasPhoto`; a vault card's face from the same contact avatar route
(`VaultResource` gives `route('api.v1.contacts.avatar.show')`, i.e.
`{base}/api/v1/vaults/{vault}/contacts/{contact}/avatar`); the pictures of a page from the file
addresses its cached parts already keep (`TemplateFile.content`).
**Rationale**: Android had to keep `avatarUrl` because its rows lost it; here every address is derived
or already kept. A vault card offline cannot know if a face has a photo (`CachedFace` is `id` and
`name`, frozen in V2), so it asks the table: a photo found at the derived address is shown, else
initials. An instance whose `APP_URL` differs from the typed address gives `avatar_url`s that
`authorizedImage` already refuses, so no photo was ever kept for them and nothing changes.
**Alternatives**: add `avatarURL` to `CachedFace` (changes a frozen V2 type, forces V9 copies of
`CachedVault`); store addresses per row (duplicates what `hasPhoto` plus ids already give).

## R3. One repository, two layers

**Decision**: `AvatarRepository` keeps its memory dictionary (200, one hour, emptied on session
change) as front layer and gets the copy as the second. `avatar(at:kind:)`: memory fresh → return;
copy row fresh (`syncedAt` < 1 h) → put in memory, return; otherwise ask the instance; 200 + `image/*`
→ keep in memory and copy, return; 404 → delete from both, return nil; any other failure → the stale
row, if any, else nil. New synchronous `cached(at:) -> Data?` (memory, then copy, any age) for first-frame
rendering. `OfflineCopy.context == nil` → memory only, nothing fails.
**Rationale**: the memory layer already exists and avoids a store read per row while scrolling; the
copy gives persistence. `ProfileRepository.photo(_:)` calls the same repository (`kind: .face`),
deleting its own dictionary and owner bookkeeping.
**Alternatives**: copy only (store read at every row appearance); a second repository for the own
photo (duplicates download, session and trimming rules).

## R4. Kinds and caps

**Decision**: `PhotoKind` raw `face` or `picture`. Faces: contacts, related people, vault cards, own
photo (both sizes). Pictures: image fields and avatar fields of a contact's page. After each insert,
rows of that kind beyond 200 / 30, ordered by `syncedAt` descending, are deleted. `syncedAt` is the
phone's `now()` at reception, as for every row.
**Rationale**: spec FR-007, Android parity; large pictures never push faces out.

## R5. First frame

**Decision**: view models that hold `state.avatars` fill it from `cached(at:)` when they show rows
or a page (from the copy, from an answer, or in `init` for the account button), before any task runs;
`loadAvatars()` then refreshes what is older than an hour and updates the state. A row never shows
initials then the photo when the phone already has it.
**Rationale**: `FaceView` draws what `state.avatars` holds; no view change is needed, so no
accessibility change.

## R6. Documents that said "memory only"

**Decision**: amend, in the same pull request, `constitution.md` (Principle VIII: the copy may hold
photos; PATCH 2.1.1), `contracts/offline-copy.md` ("What a feature never does": delete the photo
bullet, add the photos section), `docs/architecture.md` (Photos), `docs/FEATURES.md`; add a one-line
"Superseded by `specs/025-offline-photos`" to `005` R3/R4, `010` R6 and `024` User Story 2 rather than
rewriting history; fix the code comments that say photos are never kept.

## R7. Photo replaced or removed

**Decision**: `ProfileRepository.uploadPhoto` removes the own photo rows (both sizes) from memory
and copy, as it emptied its dictionary; a contact's photo changed on the web is picked up when its
hour is over. 404 drops the row (R3).
