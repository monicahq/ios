# Contract: the People screen

From the design's frame "iOS · People" (`People.dc.html`), using this app's colours
(`Color.groupedPage`, `groupedCard`, `ink`, `groupedMuted`, `hairline`) and floating styles
(`Theme/FloatingStyles.swift`), as the dashboard does.

## Layout

```text
 (RF)        ( [P] Personal ⌄ )        (⋯)      ← VaultTopBarView; ⋯ disabled ("More actions for people")
──────────────────────────────────────────────
 People                                          ← large title, header
 ( 🔍 Search                              ⊗ )   ← capsule search field
 ( Everybody | Favourites | Partial )            ← segmented Picker
 Not up to date. Last updated 3 hours ago.       ← only when the list comes from the copy
 B                                               ← section header (letter), header trait
┌────────────────────────────────────────────┐ A
│ (BG) Ben Geller                         2mo │ B
│      ben@geller.com                         │ C
├────────────────────────────────────────────┤ …   ← letter index, right edge
│ (CW) Carol Willick ★                    5mo │ R
└────────────────────────────────────────────┘ #
 R
┌────────────────────────────────────────────┐
│ (RF) Regis Freyd  Me                        │   ← "Me": no last spoke
│ (MH) Mr. Heckles                          — │
│      Partial contact · Neighbour            │
└────────────────────────────────────────────┘
 (Try again)                                     ← only when a later page failed
 ( ⌂ Dashboard | 👥 People | 🔑 Things | 📖 Knowledge )   (+)   ← VaultTabBarView, People selected
```

- `List` with `.insetGrouped` style, `groupedPage` background, `groupedCard` rows, separators inset
  after the face. The first section (title, search, filter, notice) has no card background.
- Row: face 40 pt (`FaceView`), name (`.body`, wraps rather than being cut, at every
  size), star (`star.fill`, `groupedMuted`) and "Me" (`.subheadline`, `groupedMuted`) after it,
  second line (`.subheadline`, `groupedMuted`, wraps), last spoke on the right (`.subheadline`,
  `groupedMuted`, monospaced digits). Minimum height 62 as the design.
- Letter index: `.caption2.weight(.semibold)`, `Color.ink`, each letter at least 15 pt tall, a 44 pt
  wide strip; hidden at accessibility text sizes and when there are no rows.
- Empty: "Nobody here yet" (no query) or "No Results" + "Check the spelling or try a new search."
  centred under the filter.
- Failed with no copy: the error's message and "Try again", as the dashboard.

## Behaviour

| Control | Does |
|---|---|
| Account | opens the account sheet |
| Vault menu | switches vault, opening it on the same tab (People) / All my vaults |
| ⋯ More | disabled |
| Search field | narrows the list (instance online, copy offline); clear button empties it |
| Filter | Everybody / Favourites / Partial |
| Row | nothing yet (not a button) |
| Letter index | scrolls to the letter's section |
| Tabs | Dashboard ↔ People; Things, Knowledge disabled |
| + | disabled, "Add somebody" |
| Escape (VoiceOver two-finger scrub) | back to the vaults |

## VoiceOver

- Order: top bar, "People" (heading), search field ("Search names and nicknames", search field),
  filter ("Everybody, selected, 1 of 3"), notice, then per letter: "B, heading", each row, then the
  index, then the tab bar.
- Row: "Carol Willick, Favourite, carol@willick.com, Last spoke 5 months ago". Me: "Regis Freyd, Me".
  Never: "…, Last spoke: Never". Partial: "Mr. Heckles, Partial contact · Neighbour, Last spoke:
  Never".
- Index: "Index, adjustable, B": swipe up/down moves to the next/previous letter and scrolls.
- Disabled: "More actions for people, dimmed", "Things, tab, dimmed", "Add somebody, dimmed".
- Announcements: "No Results" when a search finds nobody; the stale notice when it appears, as the
  dashboard does.

## Wording (English source, French from Monica `lang/fr_FR.json` where it exists)

| Key | English | French |
|---|---|---|
| `people_title` | People | Personnes |
| `people_search` | Search | Rechercher |
| `people_search_label` | Search names and nicknames | Rechercher un nom ou un surnom |
| `people_filter` | Filter people | Filtrer les personnes |
| `people_filter_all` | Everybody | Tout le monde |
| `people_filter_favourites` | Favourites | Favoris |
| `people_filter_partial` | Partial | Partiels |
| `people_partial_contact` | Partial contact | Contact partiel |
| `people_partial_detail %@` | Partial contact · %@ | Contact partiel · %@ |
| `people_unnamed` | Unnamed contact | Contact sans nom |
| `people_favourite` | Favourite | Favori |
| `people_me` | Me | Moi |
| `people_last_spoke %@` | Last spoke %@ | Dernier échange %@ |
| `people_last_spoke_never` | Last spoke: Never | Dernier échange : jamais |
| `people_nobody` | Nobody here yet | Personne ici pour le moment |
| `people_no_results` | No Results | Aucun résultat |
| `people_no_results_hint` | Check the spelling or try a new search. | Vérifiez l'orthographe ou lancez une nouvelle recherche. |
| `people_index` | Index | Index |
| `people_more` | More actions for people | Plus d'actions pour les personnes |
| `people_page_failed` | These people could not be loaded. | Ces personnes n'ont pas pu être chargées. |
| `dashboard_add_contact` | Add somebody (was Add contact) | Ajouter quelqu'un |

"Today" and the short elapsed forms ("3d", "2w", "1mo") come from Foundation (research R4); "Try
again" reuses `vaults_try_again`; the tab names reuse `dashboard_tab_*`.
