# Research: Mark a contact as a favourite from their page

No NEEDS CLARIFICATION was left in the Technical Context. The decisions below settle how.

## R1. Which endpoint, and what to send

- **Decision**: `PUT /api/v1/vaults/{vault}/contacts/{contact}/favourite`, JSON body
  `{"favourite": <wanted state>}`, the wanted state being the opposite of what the star shows.
- **Rationale**: it is the API's only way to change the mark (`routes/api.php` line 526,
  `Api\ContactFavouriteController`). Its documentation asks for the state rather than a toggle so
  that a repeat or a stale reading can only confirm (`resources/docs/api/06-contacts.php`). It answers
  200 with the contact resource, the same shape as `GET …/contacts/{contact}`, which the app already
  decodes as `ContactSummaryResource`.
- **Alternatives considered**: a toggle (none exists, and the API advises against it); reloading the
  contact after the PUT (a second request for what the answer already holds).

## R2. When the star changes: after the answer, not before

- **Decision**: the star keeps its state with a progress indicator while the request is under way,
  and shows the answered state when it comes. No optimistic change.
- **Rationale**: constitution VIII, "every action that changes data MUST reach the instance first";
  SC-004, never show a state the instance did not confirm. The request is small, so the wait is
  short and the progress makes it visible.
- **Alternatives considered**: optimistic change rolled back on failure (shows, for a moment, a
  state that may never exist, and a rollback is harder to perceive with VoiceOver).

## R3. Where the code goes

- **Decision**: `ContactPageRepository.setFavourite(_:vaultID:contactID:) async throws(ApiError) ->
  ContactSummary`, which sends the PUT and keeps the answer as the contact part of the copy, with
  `serverUpdatedAt` from `updated_at`. `ContactViewModel.toggleFavourite()` drives the state.
- **Rationale**: the repository already owns the contact part and its copy (single source of truth,
  principle II); `VaultRepository.create` is the existing pattern for a write (`authorized(method,
  path, json:)`, `ApiError`). One consumer, so no protocol or use case (principle I).
- **Alternatives considered**: `ContactRepository` (the list's repository: it does not own the page's
  copy); a new `FavouriteRepository` (a type for one call).

## R4. The offline copy after a change

- **Decision**: only the contact part of the page's copy is updated. The contact list and the
  dashboard's Favourites keep their copy until they next load from the instance, which they do each
  time they are shown online.
- **Rationale**: FR-007 and FR-008; the copy only holds what the instance answered (the PUT answer is
  such an answer). Rewriting other tables would mean the page reaching into the list's and the
  dashboard's copies for a change they pick up anyway.
- **Alternatives considered**: patching the list's and dashboard's copies (more code in three places
  for a gain visible only offline, where they already say "Not up to date").

## R5. Errors, as the page says them

| What happened (`ApiError`) | State | Message |
| --- | --- | --- |
| `.failed(.unreachable)`, `.failed(.timeout)` | star unchanged, `favourite = .failed(.offline)` | "Monica cannot be reached. The favourite was not changed." |
| `.notFound` | `contact = .notFound`, copy forgotten | the page's existing "contact not found" |
| `.failed(.sessionEnded / .sessionExpired)` | nothing: the session manager shows the welcome screen | none |
| `.failed(.cancelled)` | `favourite = nil` | none |
| anything else (`.failed(other)`, `.invalid`) | star unchanged, `favourite = .failed(.other(error))` | "The favourite could not be changed." |

- **Rationale**: the same mapping as `openFile` and `loadPart` already use, so the page speaks with one
  voice.

## R6. One change at a time

- **Decision**: `toggleFavourite()` returns at once while `state.favourite` is `.saving`; the button is
  also drawn inactive then.
- **Rationale**: FR-003. Guarding in the view model, not only in the view, keeps it testable.

## R7. Leaving the page during a change

- **Decision**: the event runs in an unstructured `Task` started by the entry view (like `openFile`), so
  leaving the page does not cancel a request already sent. Its answer still updates the copy; the
  view model is then gone and nothing shows.
- **Rationale**: spec edge case "Leaving the page while the change is under way".

## R8. Accessibility of a badge on a face

- **Decision**: the star is its own `Button`, outside the face's ignored-children element, read after
  the face: label "Add {name} to favourites" / "Remove {name} from favourites", trait
  `.isSelected` when a favourite, inactive while saving. Visual badge 30 pt as today, touch target
  44 × 44 pt (`contentShape`). The face's label keeps "{name}, favourite". Result announced with
  `AccessibilityNotification.Announcement` ("Marked as a favourite." / "No longer a favourite."),
  failures too. The filled ↔ outlined change is a cross-fade, none with Reduce Motion.
- **Rationale**: FR-010 to FR-013; mirrors the web (`aria-pressed`, `aria-label`). The outlined state
  uses `Color.groupedMuted` on `Color.groupedCard` with a `Color.faceOutline` ring, checked at 3:1 or more against
  the page in light and dark (contrast rule for controls); the filled state keeps today's colours.
