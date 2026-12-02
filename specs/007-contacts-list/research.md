# Research: People (the contacts of a vault)

Every decision below was checked against Monica `main` at `a73bc8932`, its API docs
(`resources/docs/api/06-contacts.php`), the web People screen
(`resources/views/app/vaults/contacts/index.blade.php`, `app/ViewModels/Vaults/ContactsViewModel.php`,
`app/Enums/ContactGroupingEnum.php`, `app/Enums/ContactListColumnSourceEnum.php`) and this app at
`2b6accf` (vault dashboard merged).

## R1. One request per page, 100 people a page

- **Decision**: the list is
  `GET /api/v1/vaults/{v}/contacts?filter={all|favourites|names-only}&sort=name&per_page=100&page={n}`,
  plus `&query={text}` while searching. `meta.total` says how many there are; the next page is asked
  while fewer rows are loaded than `total`.
- **Rationale**: the instance decides who is listed, in which order (name, filed as the account's
  language files people) and who matches a search (accents ignored, nickname included): FR-006,
  FR-007. 100 is the API's largest page, so a 500-person vault is 5 requests, far under the 60 a
  minute.
- **Alternatives considered**: `contact-summaries` (500 a page, but no favourite, photo, columns nor
  search; and it mixes partial contacts in); loading every page at once (a 5,000-person vault would
  spend 50 requests of the minute's 60 before the person scrolls).

## R2. Next page when the end comes into view; one page at a time

- **Decision**: the row five from the end of what is loaded asks the view model for the next page
  (`loadMore()`), which does nothing while a page is on its way, when everybody is loaded, or after a
  page failed (then a "Try again" row ends the list and asks again).
- **Rationale**: the native `List` is lazy, so the rows that appear say where the person is. A
  failing page keeps the rows already shown (spec edge case).

## R3. The second line: the vault's list columns

- **Decision**: each contact of the answer carries `columns` (`source`, `values`), what the web's People
  screen shows beside the name, in the vault's order. The second line is the first value of the first
  column holding one, leaving out `last-spoke`, which has its own place on the right. A partial
  contact's line is "Partial contact", followed by " · " and that value when there is one. A pure
  function `secondLine(columns:isPartial:)` decides it, and the copy keeps its result.
- **Rationale**: clarification of 2026-12-02. The values are already written as the web writes them,
  dates included, so the app formats nothing.
- **Alternatives considered**: the relationship to the person (the design's "Ross's son"): the API
  does not give it; adding it is a Monica change left for later.

## R4. "Last spoke" is a day, said short in the row and in full for VoiceOver

- **Decision**: `last_interaction_at` ("the Last in touch date… what Last in touch and Last spoke
  read", the day of a life event, as seconds) is kept as a `Day` (its UTC calendar day). The row shows
  a new pure `shortElapsed(_ day: Day, today: Day, locale:)`: "Today", then the largest unit with
  `DateComponentsFormatter` (`unitsStyle = .abbreviated`, one unit) over the same rounding as
  `relativeDay` ("3d", "2w", "1mo", "1y"; "3 j", "2 sem.", "1 mois", "1 an" in French). VoiceOver
  reads `relativeDay` ("2 weeks ago") after "Last spoke". Never: "—", read "Never". "Me": nothing.
- **Rationale**: the same counting as the dashboard (no "23 hours ago"), worded by Foundation in the
  person's language (principle VI), computed when shown, so a copy stays right (FR-014).

## R5. Letter groups follow the instance's order

- **Decision**: a pure function `indexLetter(of name: String, locale:)` takes the first character of
  the name, removes its diacritics and case for the locale (`É` → `E`), and answers it when it is a
  letter, else "#". Consecutive rows sharing a letter form one group; the instance's order is never
  changed, so a letter can come back in an account that files people by family name (spec edge case).
  The index lists each letter once, in the order they first appear.
- **Rationale**: re-sorting would contradict the instance (SC-001). Letters of any script are kept as
  they are (a name in Japanese shows its first kana), as iOS Contacts does.

## R6. Search: the instance online, the copy offline, only the latest answer shown

- **Decision**: `setQuery(_:)` updates the field at once, then waits 300 ms (an injected `pause`, a
  no-op in tests) and asks page 1 with `query`. Each search runs in one task stored by the view
  model, cancelled by the next keystroke, and an answer whose query is no longer the field's is
  dropped. When the instance cannot be reached, the view model narrows the copy of the current
  filter with a pure `matches(_ row:, query:)` (name and nickname contain the text, case and
  diacritics ignored) and shows the "Not up to date" notice.
- **Rationale**: FR-007, FR-015, acceptance scenario 2.4. Searches answered by the server are an
  exception principle VIII allows: search answers are not kept in the copy.
- **Alternatives considered**: `.searchable` (needs the navigation bar the screen hides, as the
  dashboard does; the design puts the field in the content).

## R7. The three filters are a native segmented `Picker`

- **Decision**: `Picker(selection:)` with `.segmented` style: Everybody, Favourites, Partial (the web's
  "Partial contacts", shortened as the design does). Choosing one shows that filter's copy at once,
  then its page 1 (with the query, if any). Everybody is selected at every opening.
- **Rationale**: the design's iOS frame is the system segmented control; it gives selection state,
  VoiceOver ("selected, 1 of 3"), Switch Control and keyboard for free.
- **Alternatives considered**: remembering the filter with `PUT /me/contact-list-view` as the web does
  (a write, out of scope for a read-only screen; can come with sorting).

## R8. Two tabs that work: a container keeping both screens, still a custom tab bar

- **Decision**: `VaultDestination` now shows `VaultRoute`, which owns `@State tab: VaultTab`
  (`dashboard`, `people`) and the shared `VaultTabBarView` (renamed from `DashboardTabBarView`), taking
  the selection and a closure. The dashboard is always built; People is built the first time it is
  chosen and then kept. The screen not shown stays in the hierarchy with `opacity(0)`,
  `allowsHitTesting(false)` and `accessibilityHidden(true)`, so each keeps its scroll position and
  its loaded rows when the person comes back. Things, Knowledge and the add button stay disabled.
- **Rationale**: `specs/006-vault-dashboard/research.md` R9 planned a `TabView` once People works.
  Re-examined: two of four tabs are still disabled, which `TabView` cannot show, and the vault is a
  screen pushed in the vaults' `NavigationStack`, where Apple advises against a `TabView`. The custom
  bar already has the tab bar trait, selection and Large Content Viewer. Recorded in Complexity
  Tracking; `TabView` comes back when every tab works and the vault becomes the root.
- **Alternatives considered**: switching views with `if`/`switch` (rebuilds the screen and loses its
  scroll and rows at each switch); `TabView` with its bar hidden (inside a pushed screen, and
  disabled tabs still impossible).

## R9. One top bar for both screens

- **Decision**: the dashboard's top bar (account button, vault menu, trailing round button) moves out
  of `DashboardScreen` into `VaultTopBarView`, which takes the vault, the vaults, the closures and its
  trailing button. The dashboard passes its disabled search; People passes a disabled "More" button
  (`ellipsis`, "More actions for people", the web's label of the same menu holding sort and
  statistics). People reads the vault and the vaults from `VaultRepository`'s copy (`cachedVault`,
  `cachedVaults`), which the vaults list and the dashboard just wrote: no request of its own.
- **Rationale**: principle I: now two consumers.

## R10. A native `List`, a custom letter index

- **Decision**: the screen is a `List` in `.insetGrouped` style (iOS draws the design's rounded cards,
  inset separators, and section headers), its title, search field, filter and notice in a first
  section without background. One `Section` per letter group, header the letter (header trait). The
  letter index is a narrow `VStack` overlaid on the right edge, driving a `ScrollViewReader`: tapping
  or dragging over a letter scrolls to its section (no animation under Reduce Motion). For VoiceOver
  it is one element, "Index", adjustable (`accessibilityAdjustableAction`): swipe up and down moves
  letter by letter and scrolls (FR-010). At accessibility text sizes the index hides; search and
  scrolling stay.
- **Rationale**: `List` is lazy for thousands of rows; iOS 26's built-in `sectionIndexLabel` does not
  exist on iOS 18, and one custom index for every version is simpler than two.
- **Rows**: one VoiceOver element each (`accessibilityElement(children: .combine)` with an explicit
  label), not a button while a person cannot be opened (FR-013). The face is 40 pt (`FaceView` gains a
  `size`), photos asked when the row appears through `AvatarRepository`, never kept, initials offline.

## R11. The offline copy: one record per contact, a position per filter (schema V4)

- **Decision**: schema V4 adds `CachedContact`, a real record: the five sync fields, `vaultID`, name,
  nickname, favourite, partial, me, second line, last spoke, photo presence, and three optional
  positions, one per filter (`allPosition`, `favouritePosition`, `partialPosition`). `Freshness` rows
  `contacts:<vault>:<filter>` say when each filter's list was answered. Page 1 of a filter (without a
  query) makes that filter's list exactly page 1: other rows lose that filter's position, and a row
  with no position left is deleted, through `reconcile` (a record with a change waiting is never
  touched). Later pages add positions after. Searches are not kept (R6).
- **Rationale**: principle VIII asks every record to carry sync fields; contacts will be written
  offline one day (unlike the dashboard's computed sections, `specs/006-vault-dashboard` R4), and one
  record per contact, shared by its filters, is what that needs. The copy holds what was loaded; the
  people not scrolled to online are not offline (SC-005 counts the people loaded).
- **Alternatives considered**: one JSON blob per filter as the dashboard does (a contact is a record
  the person will edit; three copies of the same person); keeping the copy while page 1 answers and
  merging later pages (a contact deleted on the web would stay forever below page 1).
- **Erasure**: unchanged: the same store, erased by `SessionManager` and after 30 days. A 404 for the
  vault forgets its contacts with its dashboard.

## R12. What stays inert, and its words

- **Decision**: "More", Things, Knowledge and the round add button are `.disabled(true)` (dimmed, read
  "dimmed"); rows are plain elements. The add button reads "Add somebody", the web's words, on both
  tabs (replacing "Add contact"). The People tab of the bar becomes enabled.
- **Words** (web wording and French, `lang/fr_FR.json`): People / Personnes, Everybody / Tout le monde,
  Favourites / Favoris, Partial / Partiels, Partial contact / Contact partiel, Search names and
  nicknames / Rechercher un nom ou un surnom (placeholder "Search" / "Rechercher" as the design),
  Nobody here yet / Personne ici pour le moment, No Results / Aucun résultat, Check the spelling or try
  a new search. / Vérifiez l'orthographe ou lancez une nouvelle recherche., Unnamed contact / Contact
  sans nom, Favourite / Favori, Me / Moi, Last spoke %@ / Dernier échange %@, Never / Jamais, Index /
  Index, More actions for people / Plus d'actions pour les personnes, Add somebody / Ajouter quelqu'un,
  Try again / Réessayer.
