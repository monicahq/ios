# Contract: the dashboard screen

From the design's frame "iOS · Vault sections (v2)", using this app's colours (`Color.groupedPage`,
`groupedCard`, `ink`, `groupedMuted`) and floating styles (`Theme/FloatingStyles.swift`).

## Layout

```text
 (RS)        ( [P] Personal ⌄ )        (🔍)      ← floating top bar, glass circles and capsule
──────────────────────────────────────────────
 Dashboard                                       ← large title, header
 Not up to date. Last updated 3 hours ago.       ← only when a part comes from the copy
┌────────────────────────────────────────────┐
│ [▣] Timeline                       656   ›⌄ │  ← header: a button, folds the section
│ (◷) Trip to London               4 days ago │
│     With Phoebe Buffay, Richard Burke       │
│ (◷) Cooking class               2 weeks ago │
│     With Gunther, Joey Tribbiani            │
│ (◷) …                                       │
│ See the whole timeline                    › │  ← disabled until the timeline screen exists
└────────────────────────────────────────────┘
┌ Needs your attention                    3 ⌄ ┐  rows: (RG) Rachel Green's birthday · Rachel Green · in 8 days
┌ Favourite people                        3 ⌄ ┐  rows: (face) Phoebe Buffay
┌ Recently viewed                         5 ⌄ ┐  rows: (face) Nora Bing · today
                                                   (scrolls under the bars; last card clears the tab bar)
 ( ⌂ Dashboard | 👥 People | 🔑 Things | 📖 Knowledge )   (+)   ← floating tab bar, add button
```

- Cards: `groupedCard` background, corner radius 26, inner rows separated by hairlines inset after
  the icon, as the design. Card spacing 16; screen margins 16.
- The chevron points right when folded, down when unfolded (rotation off under Reduce Motion).
- Timeline and Needs your attention rows are not tappable, so they draw no chevron. Favourite people
  and Recently viewed rows open the contact's page and end with a chevron: see
  `specs/013-vault-dashboard-contact-links/contracts/ui.md`.

## Wording (English source, French from Monica `lang/fr_FR.json`)

| Key | English | French |
|---|---|---|
| `dashboard_title` | Dashboard | Tableau de bord |
| `dashboard_timeline` | Timeline | Chronologie |
| `dashboard_attention` | Needs your attention | À traiter |
| `dashboard_favourites` | Favourite people | Personnes favorites |
| `dashboard_recent` | Recently viewed | Consultés récemment |
| `dashboard_whole_timeline` | See the whole timeline | Voir toute la chronologie |
| `dashboard_all_reminders` | All reminders | Tous les rappels |
| `dashboard_all_favourites` | All favourites | Tous les favoris |
| `dashboard_nothing_yet` | Nothing here yet | Rien ici pour l’instant |
| `dashboard_nobody_yet` | Nobody here yet | Personne ici pour le moment |
| `dashboard_nobody_opened` | Nobody opened yet | Aucune page ouverte pour le moment |
| `dashboard_with %@` | With %@ | Avec %@ |
| `dashboard_section_failed` | This part could not be loaded. | Cette partie n’a pas pu être chargée. |
| `dashboard_try_again` | reuses `vaults_try_again` | |
| `dashboard_expanded` / `_collapsed` | Expanded / Collapsed | Développé / Réduit |
| `dashboard_all_vaults` | All my vaults | Tous mes coffres |
| `dashboard_switch_vault` | Switch vault | Changer de coffre |
| `dashboard_search` | Search | Rechercher |
| `dashboard_tab_dashboard` … `_knowledge` | Dashboard, People, Things, Knowledge | Tableau de bord, Personnes, Objets, Connaissances |
| `dashboard_add_contact` | Add contact | Ajouter un contact |

Counts of contacts in the vault menu reuse `vault_contacts %lld` and `vault_default`. Relative days
come from `RelativeDateTimeFormatter`, months and years from `Date.FormatStyle`. "See the whole
timeline", "With %@", "All my vaults" and the a11y strings have no web text; their French follows
the web's vocabulary ("coffre", "chronologie").

## VoiceOver

Reading order: account, vault menu ("Personal, Switch vault, button"), search ("Search, dimmed"),
title (header), notice, then each section, then the tab bar, then Add contact.

| Element | Read as |
|---|---|
| Section header | "Timeline, 656, Expanded, button", header trait; activating folds |
| Timeline row | "Trip to London, With Phoebe Buffay, Richard Burke, 4 days ago" (one element) |
| Attention row | "Rachel Green's birthday, Rachel Green, in 8 days" |
| Person row | "Phoebe Buffay" / "Nora Bing, today" |
| Disabled link | "All favourites, dimmed, button" |
| Section failed | "This part could not be loaded." then "Try again, button" |
| Tab | "Dashboard, selected, tab, 1 of 4"; "People, dimmed, tab, 2 of 4" |
| Add contact | "Add contact, dimmed, button" |

Icons, faces and chevrons are hidden. An announcement is posted when the screen goes stale or
fresh, as `VaultScreen` does today.

## Sizes

- Every button, including the folded header, the floating circles and each tab, is at least 44 × 44
  pt; the tab bar is 62 pt high as the design, growing with Dynamic Type.
- At accessibility sizes: the count moves under the title, row times move under their text, tab
  labels are hidden and the tabs keep their icons, with the Large Content Viewer
  (`accessibilityShowsLargeContentViewer`) showing the label on long press.
