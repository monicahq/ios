# Contract: the whole-timeline screen

## Entry

Contact page, Overview tab, Timeline block: "See the whole timeline" (`contact_see_whole_timeline`),
now active, shown when `ContactTimeline.hasMore`. Tapping it pushes the screen.

## Layout

```text
‹ Back           Timeline              ← principal: "Timeline" / name below (one header)
                 Chandler Bing
──────────────────────────────────────
 ⓘ Not up to date. Last updated 3 hours ago     ← only when stale
 Upcoming · 2 entries                           ← header
 ┌──────────────────────────────────────┐
 │ ◷ Trip to Tulsa · March 3, 2027      │       ← full date (R8)
 │ ◷ Wedding anniversary · 2027         │
 └──────────────────────────────────────┘
 2026 · 14 entries                              ← header, full count
 ┌──────────────────────────────────────┐
 │ ◷ Dinner at Central Perk · 9/8       │
 │   Central Perk · With Joey, Ross     │
 │ …                                    │
 └──────────────────────────────────────┘
 2025 · 9 entries
 …
          ( ProgressView )                      ← footer while more exist
──────────────────────────────────────
 [ Dashboard ] [ People ] …                     ← vault tab bar, as on the contact page
```

Rows reuse `TimelineRowView` (with `showsYear` in Upcoming); cards and captions as in
`ContactOverviewView`.

## States

| State | Shows |
|-------|-------|
| loading, nothing kept | centred `ProgressView`, label "Loading the timeline" |
| loaded | sections; stale notice when `staleSince` |
| loaded, empty | web empty state: "Nothing on :name's timeline yet" + its line (name, or the generic `contact_no_timeline` when no name is kept) |
| failed, nothing kept | the error's message and "Try again" |
| not found | `contact_not_found` and "Go back" |
| footer loading | `ProgressView` (label "Loading the timeline"), its `.task` asks the next page |
| footer failed | "The next entries could not be loaded." and "Try again" |

Pull to refresh on every loaded state.

## Accessibility

- The principal title is one element, a header: "Timeline, Chandler Bing".
- Section captions carry the header trait.
- Each row is one element (as on the contact page), read in order: title, date, place, note, people.
- When a page arrives, VoiceOver announces "N more entries loaded"; a failed page announces its message;
  the stale notice is announced as on other screens (`staleAnnouncement`).
- "Try again" is a button of at least 44 pt; all text wraps at every Dynamic Type size; no custom
  animation (Reduce Motion unaffected).
- The escape gesture and swipe back go back (standard navigation bar).
