# Contract: The Search screen

What the person sees and hears, state by state. The screen (`SearchScreen`) is stateless: it draws
`SearchUiState` and calls closures. Every state below has a preview in light, dark, the largest
accessibility text size and French.

## Entry

- Dashboard top bar: the round magnifying-glass button, now enabled, label "Search" (existing key
  `dashboard_search`). Tap → the Search screen is pushed (`VaultsDestination.search`).
- People's top bar keeps its disabled "More" button: People has no search button of its own.

## Layout, top to bottom

1. Navigation bar, visible: system back button, large title "Search" (header trait by the system).
2. System search bar, always shown, active on arrival with the keyboard up. Prompt "A name, a word,
   a detail". The system field takes no custom accessibility label: VoiceOver reads "Search field"
   and the prompt. Clear button empties the field; Cancel empties it
   and hides the keyboard; the keyboard's Search key searches at once.
3. Segmented control "This vault" | "Every vault", full width, under the search bar, never
   scrolling away; accessibility label "Where to search".
4. Content, one of:

| Phase | Content |
|---|---|
| `idle` | `ContentUnavailableView`: magnifying glass, "Nothing searched yet", "Finds people by their name, what is written on them, and the people linked to them." |
| `tooShort` | `ContentUnavailableView`: "Type at least two letters or digits to search." |
| `searching` | a centred `ProgressView` labelled "Search" for VoiceOver |
| `found` | inset-grouped `List`: a header row with the count line ("3 results for “farms” in this vault") and a small spinner while `isSearching`, then one row per person; at the end a spinner while `isLoadingMore`, or a "Try Again" row when `pageFailed` |
| `nothing` | `ContentUnavailableView`: "Nothing matches “farms”", hint by scope |
| `offline` | the offline notice (`icloud.slash` + "Offline: only the names and details of the people kept on this iPhone are searched. Last updated 3 hours ago.") then the rows, sorted by name; with no match, "Nobody kept on this iPhone matches “farms”." and Try Again |
| `needsConnection` | `ContentUnavailableView`: `wifi.slash`, "Searching needs a connection.", Try Again |
| `unavailable` | `ContentUnavailableView`: `exclamationmark.magnifyingglass`, "Search is unavailable right now", the web's explanation, Try Again |
| `failed` | `ContentUnavailableView`: the error's message, Try Again |

The vault's floating top bar and tab bar are not shown.

## A row

```
(DS)  Dwight Schrute  [Archived]
      Dunder Mifflin                    ← only with "Every vault"
      Employer · Schrute Farms          ← only when found in a value
```

- Face: 40 pt (scaled), initials on the neutral colour, hidden from VoiceOver.
- Name: body, bold on the words typed. Second and third lines: subheadline, secondary colour, bold on
  the words typed.
- "Archived": caption text in a capsule with a 1 pt border (3:1 against the row), never colour alone.
- Not a button: no chevron, no button trait, no tap action (FR-013).
- VoiceOver: one element, e.g. "Dwight Schrute, Archived, Vault Dunder Mifflin, Found in Employer:
  Schrute Farms".
- Text wraps at every size; at accessibility sizes the face goes above the name (as People's rows).

## Announcements

When an answer comes or the phase changes, the screen posts `announcement`, which speaks about the
text and scope of the answer (`SearchUiState.answered`), never the text being typed. "Too short" is
posted at low priority so it does not cut the echo of the keys. While a newer search runs over the
results, the count line's value is "Searching"; the loading-more spinner reads "Loading more
people". The announcements are: the count line, too short, nothing matches, the
offline notice (or its no-match line), "Searching needs a connection.", "Search is unavailable right
now", the error message, the page failure.

## Keyboard and gestures

- Scrolling hides the keyboard. Back: the system back button, the edge swipe, VoiceOver's escape.
- Full Keyboard Access: the field, the segmented control, Try Again and back are reachable.
- No custom animation; the system's push respects Reduce Motion.
