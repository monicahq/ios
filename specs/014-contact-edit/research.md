# Research: Edit and Delete a Contact

Sources: the app's code (`docs/architecture.md`, specs 009 and 012) and the Monica API
(`routes/api.php:509-533`, `app/Http/Controllers/Api/*`, `resources/docs/api/06-contacts.php`,
`11-templates.php`). Every endpoint exists; the instance must be at least **v6.0.0-preview.2** for all of
them (ways of writing the name and partial came with preview.1, the template change with preview.2).

## R1. One edit screen, presented as a sheet over the contact's page

- **Decision**: `ContactEditRoute` / `ContactEditScreen` (stateless) / `ContactEditViewModel`, presented as
  a full-height sheet from `ContactRoute`, like New vault (`NewVaultScreen`: own Cancel button,
  `interactiveDismissDisabled` while there are unsaved name changes, discard question as an `.alert`).
  The Edit button of `ContactTopBarView` gets an `onEdit` closure and stops being disabled.
- **Rationale**: the web's edit page is a separate page; a sheet keeps the page below it and returns to it
  on close. The discard flow already exists and is tested.
- **Alternatives**: pushing a destination on the vaults' stack (rejected: the edit screen is a modal task
  with Cancel/Save, and the tab bar must not show under it); editing in place on the page (rejected by the
  spec).

## R2. What the edit screen reads, online and offline

- **Decision**: extend the `.contact` part. `ContactSummary` gains the name parts (`prefix`, `firstName`,
  `middleName`, `lastName`, `suffix`, `nameOrder`), `nickname`, `maidenName`, `nameRepresentations`
  (optional: nil on an instance that does not send them) and `structureVersionID`. They come from the same
  `GET …/contacts/{contact}` the page already loads (`ContactResource` carries them all), so the edit
  screen opens at once from the page's state, fresh or from the copy, with no request of its own.
- **Copy**: the part is JSON in `CachedContactPart`, so no schema change; new keys are optional when
  decoding, so a copy written before still opens (its edit fields show empty until the next answer, and
  "Not up to date" says so). The `DemoSeed` contact JSON gains the new keys.
- **Rationale**: one source of truth (the contact repository), offline reading for free (constitution
  VIII), no second request.

## R3. Writes: requests, bodies and errors

- **Decision**: a `ContactEditRepository` (or new methods on `ContactPageRepository`, which already owns
  the `.contact` part and `setFavourite`) for: `PUT …/name`, `PUT …/name-representations`,
  `POST`/`DELETE …/avatar`, `GET …/template-preview`, `PUT …/template`, `PUT …/template-version`,
  `PUT …/partial`, `DELETE …/contacts/{contact}`. Each confirmed answer (a `ContactResource`) is decoded as
  `ContactSummary` and written to the `.contact` part, as `setFavourite` does (spec 012, R4).
  Chosen: methods on `ContactPageRepository` (one repository per data type, constitution II).
- **Bodies**: built as dictionaries with `JSONSerialization`, like `NewVault.json()`. The name sends only
  the keys that changed; an emptied field is sent as `null` (the API clears on null, keeps on absent).
- **Errors**: `ApiError` already maps 404 → `.notFound`, 422 → `.invalid(Refusal)` with `message` and
  per-field `errors`. Policy refusals are 422 too, with the message in `message` and `errors.<field>`.
  The view model shows `refusal.fields[key]` under the matching field (name keys), else `refusal.message`
  as the section's error, as `NewVaultViewModel.show(_:)` does. Unlike the favourite, a 422 message is
  shown, since here it is useful words from the instance.
- **DELETE and 204**: `MonicaClient.send` already takes any method; a 204 has no body, so the delete
  decodes nothing (a small `Response.succeeded()` next to `decoded()`).

## R4. Photo upload

- **Decision**: add `MonicaClient.sendMultipart(url:field:filename:mimeType:data:token:)` and
  `SessionManager.authorizedUpload(...)` (same renewal and 401 retry as `authorized`). The photo is
  chosen with `PhotosPicker` (library) or a `UIImagePickerController` camera wrapper, then re-encoded on a
  background task as JPEG: longest side at most 2048 px, quality 0.8, lowered step by step until under
  5 MB; if it never fits, "The photo must be under 5 MB." without sending. Camera only when
  `UIImagePickerController.isSourceTypeAvailable(.camera)`; `NSCameraUsageDescription` in `project.yml`
  (the library picker needs no permission).
- **Uploads turned off**: the instance answers **404 with an empty message** when its `file-upload` flag
  is off, the same as an unknown contact. The app tells them apart with what it knows: a 404 on the
  upload while the contact page just loaded the contact is shown as "Uploads are unavailable on this
  account for now." (the web's words); removing a photo has no flag and keeps working. If the contact is
  really gone, the next load says so. No Monica change: the web also learns it from the flag, which the
  API does not expose; asking Monica to answer 422 instead is noted as a follow-up.
- **Storage full**: 422 on `avatar` ("This file would take the account past the storage it is
  allowed."), shown as the instance's message (English only, it is not translated on the instance).
- **413** (body too large for the server) is shown as "The photo must be under 5 MB."

## R5. Photo caches after a change

- **Problem**: a contact's photo address never changes (`…/contacts/{c}/avatar`), `AvatarRepository` keeps
  bytes for an hour by address, and every view model keeps its own `state.avatars`.
- **Decision**: `AvatarRepository.forget(_ address: URL)` after a confirmed upload or removal; the contact
  page and the edit screen reload the face at once. People, search and the dashboard ask again for every
  face shown each time they load (the repository answers from memory for the others), and replace a
  photo whose bytes changed. Removal is shown everywhere at the next load since `hasPhoto` becomes false.
- **Alternative**: a version in the address (the file id `avatar.id`): rejected for now, it changes the
  stored copies of four screens.

## R6. Templates

- **Choices**: `GET /templates` (paged, up to 100 per page) filtered on `applies_to == "contact"`,
  `is_active` and `published_version_number != nil`, in the instance's order; for each,
  `GET /templates/{t}/versions` filtered on `status == "published"`, newest first. The current one is the
  version whose `id` equals the contact's `structure_version_id`. This mirrors
  `ContactEditViewModel::templateChoices()`; it is filtering of the instance's answer, not a rule. The
  section shows only when there is a choice (web: `showsTemplatePanel`).
- **Loaded when the section first shows**, online only; offline the section says it needs a connection.
- **Preview**: `GET …/template-preview?template={uuid}&structure_version_id={id}` → set aside, brought
  back, reminders stopped and restarted, `is_change`. Then `PUT …/template` with the same two values (also
  for another version of the current template: `PUT …/template` accepts it, so `template-version` is not
  needed). After the change the page reloads its pages part.
- **"Read more"**: the web's consequences list is static wording in `ContactEditViewModel` (lead and lines);
  copied into the String Catalog.

## R7. Partial and delete

- **Availability**: the contact resource has no permissions block. The app shows Delete unavailable when
  `is_me`, and Make partial unavailable when `is_me` or `is_archived`, with the web's reason words. This
  is display only: the instance still decides, and any 422 it answers is shown in its own words.
- **Partial**: `PUT …/partial {"partial": true}`; the section is not shown for a partial contact (web).
  The confirmation's "reachability" line (relationships or none) needs to know whether the contact has a
  relationship: the page's relationships part answers it; while unknown, the line is left out.
- **Delete**: `DELETE …/contacts/{contact}` → 204. Then: `ContactPageRepository.forget(vaultID:contactID:)`
  (page parts), new `ContactRepository.forget(contactID:vaultID:)` removing the People row, and the
  dashboard's copy dropped for that vault (`DashboardRepository.forget(vaultID:)`), so offline nothing
  shows them. The sheet closes and `VaultsRoute` pops the contact's page (`path.popLast()`, and every
  page of that contact on the path); the screen below reloads on appear (People, dashboard and search
  already do). A 404 is treated as already deleted.

## R8. Ways of writing the name

- **Decision**: a list under Name, from `nameRepresentations`; an editor sheet per row (kind: written,
  transliteration, phonetic; language; script; pronunciation system for phonetic; full name or parts). The
  web's checks run before sending (they are the web's form checks, mirrored for immediate messages:
  "Fill in the full name or at least one name part.", "A pronunciation cannot be the name the contact is
  shown under.", the removal questions); the instance re-checks and its 422 is shown. Sent with
  `PUT …/name-representations` (`name_representations`, `display`, `nickname`, `maiden_name`) in place of
  `PUT …/name` when the list changed.
- **Language and script pickers**: the person's preferred languages first, then all of `Locale` (no list
  is copied from the web); script from the scripts `Locale` knows for the chosen language, or "Not
  specified". Pronunciation systems: the web's list (IPA, Pinyin, Romaji, Revised Romanization, Other).
- **Older instance**: a contact without `name_representations` in its answer hides this list; the plain
  name parts still save with `PUT …/name`.

## R9. Offline and failures (FR-015)

- Every write checks nothing beforehand: it is sent, and `.failed(e)` with `e.isNetwork` says the instance
  cannot be reached with "Try again" (re-sends the same change), keeping what was typed. Session ended or
  expired: nothing shown (the app goes to the welcome screen). One action at a time: while one is under
  way, every action button is disabled and the one running shows progress.

## R10. Delivery

- Three pull requests on this spec, each passing the definition of done:
  1. US1 + US2 (screen, name, delete), with the shared write and error plumbing.
  2. US3 + US4 (photo, partial).
  3. US5 + US6 (template, ways of writing the name).
