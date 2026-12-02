# Research: Contact Search

Every decision below resolves the plan's technical context; none is left open. The Android app made
the same feature (`../android/specs/008-contact-search/research.md`); where iOS decides differently,
the entry says why.

## R1. One endpoint, always asked for the People group

- **Decision**: `GET /api/v1/vaults/{vault}/search?query=…&scope=vault|account&group=people&page=n&per_page=25`
  (`contracts/monica-api.md`). The app always sends `group=people`.
- **Rationale**: `SearchRecords` honours `page` only when a `group` is named, so paging needs it; it
  also keeps the answer to people (spec, Assumptions). `data` is then empty (nobody found) or holds
  one group whose `total` and `next_page` drive paging. Same as Android. No Monica change.
- **Alternatives considered**: asking without `group` and keeping `type == contact` — wasted entity
  and life-event results, and no page beyond the first.

## R2. A `SearchRepository` for the request only

- **Decision**: a new `@MainActor final class SearchRepository` (`Monica/Data/Search/`) with one
  function, `people(vaultID:query:scope:page:) async throws(ApiError) -> SearchPage`, through
  `SessionManager.authorized` and `Response.decoded()` like every repository. It keeps nothing
  (FR-015, the named exception of Principle VIII). A 422 is turned into a `tooShort` refusal by the
  view model.
- **Rationale**: the search is its own resource of the API; putting it in `ContactRepository` would
  mix a kept list with an answer never kept. The offline part reads the copy `ContactRepository`
  already owns (R4), so the copy keeps one owner.
- **Alternatives considered**: a function on `ContactRepository` — rejected for the reason above.

## R3. When to ask: 300 ms after typing stops, latest answer only

- **Decision**: the People pattern (`PeopleViewModel.setQuery`): each change cancels the waiting
  `Task`, waits `PeopleViewModel.searchPause` through an injected `pause` (a no-op in tests), then
  asks; a `generation` counter drops any answer to an older text or scope. `searchNow()` (the
  keyboard's Search key, `.onSubmit(of: .search)`) and `tryAgain()` cancel the wait and ask at once.
  `setQuery` caps the text at 255 characters. A text with fewer than two letters or digits is never
  sent (`isLongEnough`, R6): the state becomes `tooShort`.
- **Rationale**: same pause as People (spec, Assumptions), already tested; cancelling plus the
  generation check is what makes FR-003 hold. Counting letters and digits mirrors the instance's
  rule, so a 422 does not happen in practice.
- **Alternatives considered**: `AsyncStream` + debounce from swift-async-algorithms — a new package
  for something six lines already do (Principle I).

## R4. Offline: search the copy of People already on the phone

- **Decision**: only when the instance cannot be reached (`AuthError.isNetwork`: `unreachable`,
  `timeout`), the view model asks `ContactRepository.keptPeople(vaultID:)` (new): every
  `CachedContact` of the vault, or of every vault when `vaultID` is nil, each once (one record per
  contact already, whatever its filters), with the **oldest** `Freshness.updatedAt` among the
  `contacts:<vault>:<filter>` lists of the vaults it read; nil when no list was ever kept. The pure
  `offlineMatches(_:words:vaultNames:locale:)` (R6) keeps the people whose name, nickname or second
  line (`detail`) holds every word, sorts them by name with `localizedStandardCompare`, and maps them
  to `PersonFound` with no `matched` and the vault's name from `VaultRepository.cachedVaults()`.
  Nothing is written. Any other error (`notAllowed`, `unavailable`, `unexpectedAnswer`...) is the
  instance answering: it shows its error, never the copy (FR-015c).
- **Rationale**: clarification of 2026-12-02: nothing new is stored; the copy's rules (encryption,
  erasure by `SessionManager`, 30 days) already apply. The iOS copy keeps one record per contact with
  name, nickname and the first list column, which is what is searched; Android keeps the full list
  columns, iOS only the first (`specs/007-contacts-list/research.md`, R3), so iOS searches a little
  less offline. The notice says only "names and details kept on this iPhone", which stays true.
- **Alternatives considered**: storing online answers — forbidden by FR-015 and useless for another
  text; falling back on every error as People does — would show partial results while the instance
  is actually answering (e.g. search engine down), which FR-016 forbids.

## R5. HTTP 503 becomes `AuthError.unavailable`

- **Decision**: a new case `AuthError.unavailable` (message `auth_error_unavailable`: "The instance
  cannot answer right now. Try again in a moment." / "L’instance ne peut pas répondre pour le moment.
  Réessayez dans un instant.", Android's wording). `Response.decoded()` and
  `SessionManager.authorizedGet` map 503 to it. The search screen shows the web's own notice ("Search
  is unavailable right now" and its explanation) for it instead of the message. 429 stays
  `unexpectedAnswer` (spec, Edge Cases).
- **Rationale**: the API answers 503 when the search engine is down; Laravel also answers 503 during
  maintenance, so every screen gains an accurate message (FR-017a). One enum case is the smallest
  change; every screen already shows `error.message`.
- **Alternatives considered**: carrying the HTTP status in `ApiError` — widens a type every caller
  switches on, for one screen.

## R6. Words, matching and bold: one pure file

- **Decision**: `Monica/Search/SearchText.swift` holds pure functions:
  - `searchWords(_:) -> [String]`: the text split on whitespace, empties dropped;
  - `isLongEnough(_:) -> Bool`: at least two letters or digits (`Character.isLetter || isNumber`);
  - `matchesEveryWord(_:in:) -> Bool`: every word found in one of the fields, with
    `range(of:options: [.caseInsensitive, .diacriticInsensitive])`;
  - `highlighted(_:words:) -> AttributedString`: the text with every occurrence of every word set
    `inlinePresentationIntent = .stronglyEmphasized` (bold), found with the same options;
  - `offlineMatches(...)` (R4).
- **Rationale**: Foundation's diacritic-insensitive `range(of:)` returns ranges in the original
  string, so no folding table is needed (Android had to build one). Bold through
  `AttributedString` keeps Dynamic Type and Bold Text, carries meaning without colour, and is how
  Contacts and Mail show matches. Unit tested by reading the runs' intents (Principle IV).
- **Alternatives considered**: a tinted background as Android does — iOS's own search results use
  weight only, and a background adds a contrast pair to check in light, dark and Increase Contrast.

## R7. Navigation: a destination of its own in the vaults' stack

- **Decision**: `VaultsRoute`'s `path` becomes `[VaultsDestination]`, an enum
  `case vault(VaultDestination)` / `case search(SearchDestination)`, with
  `SearchDestination(vaultID:)`. The dashboard's search button calls `onSearch`, which `VaultRoute`
  forwards and `VaultsRoute` turns into `path.append(.search(...))`. Switching vaults keeps working
  (`path = [.vault(next)]`). The search screen shows the navigation bar (`.toolbar(.visible)`, large
  title "Search"), so the system back button and edge swipe return to the vault.
- **Rationale**: pushing is how iOS opens a task you come back from (Mail, Settings). A typed array
  keeps `VaultDestination`'s tests and needs no type erasure; `NavigationPath` would lose `==` on the
  path and the existing switching test.
- **Alternatives considered**: `.searchable` on the dashboard itself — the dashboard hides its
  navigation bar and draws its own floating top bar, and its sections would have to give way to
  results; a sheet — search is not a modal task, and back/edge swipe would not apply.

## R8. The search field: `.searchable`, presented on arrival

- **Decision**: `.searchable(text:isPresented:placement: .navigationBarDrawer(displayMode: .always),
  prompt: "search_placeholder")`, with `isPresented` set to true when the screen appears (keyboard
  up, FR-002); `.onSubmit(of: .search)` calls `searchNow()`; `.scrollDismissesKeyboard(.immediately)`
  (FR-009a); `.autocorrectionDisabled()`. The field's accessibility label is "Search for".
- **Rationale**: the system search bar brings the clear button, the Search key, Cancel, Full Keyboard
  Access and Voice Control for free, and looks like every iPhone search. Cancel only dismisses the
  keyboard and empties the field (the screen stays), which is the system's behaviour.
- **Alternatives considered**: People's own rounded `TextField` — People needs it inside its floating
  chrome; here the standard bar is available and better known.

## R9. Scope: a segmented `Picker` under the field, not `.searchScopes`

- **Decision**: a `Picker` with `.pickerStyle(.segmented)` as the list's first, non-scrolling row
  (`safeAreaInset(edge: .top)` under the search bar), "This vault" / "Every vault", labelled "Where
  to search" for VoiceOver.
- **Rationale**: `.searchScopes` shows the scope bar only while the search is presented; after
  Cancel it disappears, which FR-014 forbids. A segmented `Picker` is the same control, is read
  as such by VoiceOver with the chosen segment selected, and grows at accessibility sizes.
- **Alternatives considered**: `.searchScopes(activation: .onSearchPresentation)` — hidden after
  Cancel; a menu — hides the choice behind a tap.

## R10. States and empty screens

- **Decision**: `SearchUiState.phase` (`data-model.md`): `idle`, `tooShort`, `searching`,
  `found`, `nothing`, `offline`, `needsConnection`, `unavailable`, `failed`. While a refined search
  runs, the people shown stay (`isSearching` true, a small `ProgressView` in the count line) as on
  People. `idle`, `tooShort`, `nothing`, `needsConnection`, `unavailable` and `failed` use
  `ContentUnavailableView` with a symbol (`magnifyingglass`, `wifi.slash`,
  `exclamationmark.magnifyingglass`) and, for the last three, a "Try Again" button.
- **Rationale**: `ContentUnavailableView` is the system's empty-content screen (iOS 17+), wraps at
  every text size and reads as one element. `ContentUnavailableView.search(text:)` is not used: its
  wording is the system's, not the web's (Principle VI).

## R11. Rows: People's face, no photo, no tap

- **Decision**: `SearchRowView`: `FaceView(face: Face(id:name:), photo: nil, size: 40)` (initials on
  the neutral colour), the highlighted name, an "Archived" tag (text in a bordered capsule; French
  "Archivé", singular, as Android: the web's "Archivés" is a column title), the vault's name when
  the scope is every vault (the offline account scope too), and a second line "label · excerpt"
  (label only without excerpt, nothing without `matched`). Plain rows: no button trait, no
  chevron (FR-013). One VoiceOver element: name, "Archived", "Vault Family", "Found in Employer:
  Schrute Farms", built by a pure `rowLabel` in `SearchText.swift`.
- **Rationale**: the answer has neither photo nor colour (spec, Assumptions); same look as People.

## R12. Paging: 25 a page, the next as the last rows appear

- **Decision**: `per_page=25`; the next page is asked when one of the last five rows appears
  (`.onAppear`, People's way); people already listed are dropped; a failed page keeps the rows and
  ends the list with a "Try Again" row (`pageFailed`). Offline results are not paged.
- **Rationale**: spec Assumptions; same as People.

## R13. Keeping state

- **Decision**: the view model lives as long as the destination, so rotation and the background keep
  text, scope and results with nothing more. No `@SceneStorage`.
- **Rationale**: no screen of the app restores its place after the system ends it (no
  `SceneStorage` or restored path anywhere); restoring only this screen's text would show it after
  a relaunch on the vaults list, where it is not visible. Restoration is an app-wide feature for
  later (spec FR-009). Android differs because Android recreates the screen itself.

## R14. Announcements

- **Decision**: `SearchUiState.announcement: String?` (pure, tested) gives what VoiceOver says when
  the phase changes: the count line, "Type at least two letters or digits to search.", "Nothing
  matches “…”", the offline notice, the unavailable title, or the error. The screen posts it with
  `AccessibilityNotification.Announcement` in `.onChange(of: state.announcement)`, as People does.
- **Rationale**: FR-019; keeps the decision in the testable state, the screen only posts.

## R15. Wording

French copied from `../monica/lang/fr_FR.json` where the web has the text; new texts follow
Android's. Keys follow the catalog's `screen_meaning` style.

| Key | English | French | Source |
|-----|---------|--------|--------|
| `search_title` | Search | Rechercher | web |
| `search_field_label` | Search for | Rechercher | web |
| `search_placeholder` | A name, a word, a detail | Un nom, un mot, un détail | web |
| `search_scope_label` | Where to search | Où rechercher | web |
| `search_scope_vault` | This vault | Ce coffre | web |
| `search_scope_account` | Every vault | Tous les coffres | web |
| `search_idle_title` | Nothing searched yet | Aucune recherche pour l’instant | web |
| `search_idle_body` | Finds people by their name, what is written on them, and the people linked to them. | Trouve les personnes par leur nom, ce qui est écrit sur elles et les personnes qui leur sont liées. | Android |
| `search_too_short` | Type at least two letters or digits to search. | Saisissez au moins deux lettres ou chiffres pour lancer la recherche. | web |
| `search_count_vault %lld %@` (plural) | %lld result for “%@” in this vault | %lld résultat pour « %@ » dans ce coffre | web |
| `search_count_account %lld %@` (plural) | %lld result for “%@” in every vault | %lld résultat pour « %@ » dans tous les coffres | web |
| `search_nothing %@` | Nothing matches “%@” | Rien ne correspond à « %@ » | web |
| `search_nothing_hint_vault` | Try another spelling, or search every vault. | Essayez une autre orthographe, ou cherchez dans tous les coffres. | web |
| `search_nothing_hint_account` | Try another spelling or a shorter word. | Essayez une autre orthographe ou un mot plus court. | web |
| `search_unavailable_title` | Search is unavailable right now | La recherche est indisponible pour le moment | web |
| `search_unavailable_body` | The search engine of this instance cannot be reached. Everything else works, and what you save now will be found once it is back. | (web fr_FR) | web |
| `search_offline_notice %@` | Offline: only the names and details of the people kept on this iPhone are searched. Last updated %@. | Hors ligne : seuls les noms et détails des personnes gardées sur cet iPhone sont cherchés. Dernière mise à jour %@. | Android, adapted |
| `search_offline_nothing %@` | Nobody kept on this iPhone matches “%@”. | Personne parmi celles gardées sur cet iPhone ne correspond à « %@ ». | Android |
| `search_needs_connection` | Searching needs a connection. | La recherche a besoin d’une connexion. | Android |
| `search_archived` | Archived | Archivé | web, singular |
| `search_row_vault %@` | Vault %@ | Coffre %@ | new (VoiceOver) |
| `search_row_found %@ %@` | Found in %@: %@ | Trouvé dans %@ : %@ | new (VoiceOver) |
| `search_row_found_label %@` | Found in %@ | Trouvé dans %@ | new (VoiceOver) |
| `vaults_try_again` | Try Again (existing key, reused as People does) | | existing |
| `auth_error_unavailable` | The instance cannot answer right now. Try again in a moment. | L’instance ne peut pas répondre pour le moment. Réessayez dans un instant. | Android |

`LocalizationParityTests` checks that every key exists in both languages. The relative time in the
offline notice comes from the existing `relativeTime` (Foundation's formatter).
