# Contract: the Logs screens

The page follows Profile and Preferences: the same bar, a scroll of card groups, and the same notices.

## Logs page (top to bottom)

1. **Bar**: the `AccountButton` (opens the settings menu) and the title "Logs" (header trait, focused
   for VoiceOver when the page opens).
2. `StaleNoticeView` when the page shows the copy, with a **Try again** button (an alternative to
   pull to refresh).
3. **Activity** (card title with the header trait), then its web description in secondary text.
   - One row per entry (research R8): a decorative symbol; the author (headline) and the action key
     (caption, monospaced, secondary), wrapping; the sentence (subheadline, secondary); then the
     relative time · the address (monospaced) or "No address, so this was the application itself".
   - **Footer**: **Load more** (bordered button, 44 pt) / a `ProgressView` with "Loading…" / the
     message with Try again / "Older entries need a connection." with Try again / nothing at the end.
     After a page is added, ":count rows added" is announced, as on the web.
   - **Empty**: an icon, "Nothing has happened yet" and its explanation.
4. **Emails sent** (card title, header trait), then its web description.
   - Up to 5 email rows, each a button with a chevron: the subject (headline), "To: address", the
     status capsule (symbol and word) and "Sent 2 hours ago".
   - **Browse all emails** (a full-width button, 44 pt) when `total > 5`.
   - **Empty**: an icon, "No email has been sent yet" and its explanation.
5. Pull to refresh on the whole page.

## Emails sent (full list, pushed)

The title is "Emails sent" (inline), followed by the web description "Every email we sent to your
account, most recent first. Open one to read what was sent.", then the email rows and the same
footer. The system back button is labelled by the previous title, "Logs".

## One email (pushed)

The title is the subject (or "No subject"). The screen shows "To: address", the status capsule and
"Sent :time" (with the exact date in the label), then a separator and the note "We remove the links
from this copy, since they have probably expired." (secondary, centred, italic). After that comes the
copy as text (body font, selectable, no data detectors), or "This copy was not kept.", or a
`ProgressView` while loading, or the error with Try again.

## States

| Screen | State | Shows |
|---|---|---|
| Logs | Nothing kept, loading | `ProgressView`, announced |
| Logs | Nothing kept, failed | the error with Try again, as on the other pages |
| Logs | Ready, online | both sections |
| Logs | Ready, copy | the stale notice; the kept 50 entries and 5 emails; the offline footer at the end of Activity |
| Logs | More to load | Load more |
| Logs | Loading more | the footer's `ProgressView`; the rows stay |
| Logs | More failed | the footer's message with Try again, announced |
| Logs | Complete | no footer |
| Logs | Empty | the web's empty state in the section concerned |
| Emails | as Logs' Activity | |
| Email | Copy loading / ready / not kept / failed / offline with copy (stale notice) / offline without copy (connection error) | |

## Accessibility

- The page title and the section titles carry the header trait.
- An Activity row is one element, "Michael Scott, Created the API key called Dundie awards bot,
  21 December 2026 at 14:05, 192.168.1.24", with no button trait (it does nothing). The action key is
  hidden from VoiceOver (research R8).
- An email row is one button, "A sign-in from a new place, To: michael@…, Delivered, Sent 21 December 2026 at
  14:05".
- The status is always a word. The symbol is decorative and the colour only repeats it.
- The footer's states and ":count rows added" are announced politely. Load more and Try again are
  buttons of at least 44 pt.
- At the largest accessibility size, the rows stack and wrap, long addresses wrap anywhere, and
  nothing is cut. Contrast is checked in light and dark, including the status capsules. The only
  motion is the system's (push, refresh), which follows Reduce Motion.
- Each pushed screen takes the VoiceOver focus on its title.

## Previews (light and dark)

- Logs: loading, failed, ready with each kind of row, copy (offline), loading more, more failed,
  both empty, and the largest text size.
- Emails: ready, and the footer states.
- Email: ready, not kept, loading, failed, and a long copy at the largest text size.
