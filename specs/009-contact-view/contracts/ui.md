# Contract: the contact page

From the design's frame "iOS · Contact" (`Contact.dc.html`), using this app's colours
(`Color.groupedPage`, `groupedCard`, `ink`, `groupedMuted`, `hairline`, `faceOutline`, the new
`action`) and floating styles (`Theme/FloatingStyles.swift`), as the dashboard and People do.

## Layout (Overview selected)

```text
 (‹)                               ( Edit ) (⋯)    ← floating top bar; Edit opens "Edit contact" (spec 014), ⋯ disabled
──────────────────────────────────────────────
                  ╭──────╮
                  │  CB  │★                        ← FaceView 104 pt, star badge for a favourite
                  ╰──────╯
              Chandler Bing                         ← .largeTitle.bold, header trait
          58 years old · Basic contact              ← .subheadline, groupedMuted; badges under it
 Not up to date. Last updated 3 hours ago.          ← StaleNoticeView, only from the copy
 ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐
 │  ☎   │ │  💬  │ │  ✉   │ │  📅  │                ← call, message, mail (absent without value),
 │ call │ │message│ │ mail │ │event │                  event disabled
 └──────┘ └──────┘ └──────┘ └──────┘
┌────────────────────────────────────────────┐
│ Last in touch                               │      ← facts card: label (.footnote, groupedMuted)
│ 16 years ago                                │        above value (.body)
├────────────────────────────────────────────┤
│ Reminders                                   │
│ 1 awaiting an answer                        │
├────────────────────────────────────────────┤
│ Template                                    │
│ Basic contact                               │
└────────────────────────────────────────────┘
 [Overview] (General 4) (Ways to connect 4) (Relationships 14) →   ← pill tabs, scroll sideways
 Reminders                                 Add      ← .title2.bold header; Add disabled
 ( All | Overdue | Today | Upcoming )
┌────────────────────────────────────────────┐
│ Call about the flat  [Overdue]              │
│ 01/12/2026 · yesterday · Every month        │
│ ( I remembered ) ( I forgot )               │      ← disabled
└────────────────────────────────────────────┘
 Immediate family                           Add
 PARENTS
┌────────────────────────────────────────────┐
│ (HB) Helena Bing                          › │      ← chevron only when a record
└────────────────────────────────────────────┘
 Groups                                     Add      ← whole block absent when unavailable
 Timeline                        Add life event
 2009 · 2 entries
┌────────────────────────────────────────────┐
│ (◎) The twins start kindergarten      08/09 │
│     An elementary school, Westchester       │
│     Jack and Judy drove up to see them go in│
│     With Jack, Erica, Monica                │
└────────────────────────────────────────────┘
 ( See the whole timeline )                          ← disabled, only when more
 ( ⌂ Dashboard | 👥 People | 🔑 | 📖 )   (+)          ← VaultTabBarView, People selected
```

A template page replaces everything under the tabs with its sections: per section, its title
(`.title2.bold`, header) and a card of fields, each as label (`.footnote`, `groupedMuted`) above value
(`.body`, `ink`, line breaks kept); a phone, email or url value is a link in `Color.action`; "Not
recorded" and "Hidden" (with `eye.slash`) in `groupedMuted`; a repeating field lists its rows, each row
its sub-fields, rows separated by a hairline. No section: the web's empty line.

The Relationships tab lists, per relationship type (caption), the other people: face (initials), name,
role, "Ended" for an ended one, chevron for a record.

## States

| State | Shows |
|---|---|
| contact `loading`, no copy | the top bar and a centred `ProgressView` |
| contact `failed` | the error message (`AuthError` text, as the dashboard) and Try again |
| contact `notFound` | "This contact can't be found. It may have been deleted." and Go back |
| contact `loaded` | header, facts, tabs; each part below as its own state |
| a part `loading` | a `ProgressView` in its block / tab |
| a part `failed` | its message and Try again (retries that part only) |
| `groups` `unavailable` | Groups block absent |
| any part from the copy | `StaleNoticeView(since: state.staleSince)` |
| `notice` set | an inline message under the quick actions, announced once |

## Accessibility

- Name: header; block headings and section titles: header; year captions and family captions: not
  headers (they label the group, read with it).
- Face: one element "Chandler Bing, favourite" (star not separate); badges read as words.
- Quick actions: buttons "Call", "Message", "Mail", "Add a life event" (dimmed).
- Tabs: a container with the tab bar trait; each pill a button with `.isSelected` when selected,
  label "General, 4 entries on this page".
- Facts rows and field rows: one element each, "Label, value"; a link field keeps the link trait.
- Reminder row: one element "Call about the flat, overdue, 1 December 2026, yesterday, every month",
  its two disabled buttons after it.
- Family / relationship row with a record: a button with the hint "Opens their page"; without: static.
- Every control at least 44 by 44 pt; at accessibility text sizes the quick actions wrap two by two,
  block actions go under their heading, rows stack vertically, tabs keep scrolling.
- Floating bars: Reduce Transparency uses solid fills (existing styles). Edge swipe and the escape
  gesture pop the page.
