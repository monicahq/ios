# Research: A contact's page

Every decision below was taken after reading the web app (`app/ViewModels/Vaults/ContactViewModel.php`,
`ImmediateFamilyBlock.php`, `resources/views/app/vaults/contacts/*`), the API docs
(`resources/docs/api/06-contacts.php`, `17-relationship-types.php`, `20-reminders.php`,
`22-life-events.php`, `23-relationships.php`, `27-groups.php`) and `ContactPagesResource.php` /
`FieldValueInput.php` in the Monica repository at `817dc7049` (contact pages endpoint, #8120), and
Android's `specs/009-contact-page/research.md` (pull request #18). Where both apps face the same
question, the answer is Android's; only the platform mechanics differ.

## R1: Where each part of the page comes from

**Decision**: the page is made of six **parts**, each asked, kept and shown on its own, as the vault
dashboard's sections are (`specs/006-vault-dashboard/research.md`, R4), and as Android does (R1):

| Part | Requests | Feeds |
|---|---|---|
| `contact` | `GET /vaults/{v}/contacts/{c}` | header, badges, facts card (Last in touch, Template) |
| `pages` | `GET …/contacts/{c}/pages` | template tabs and their counts, quick actions |
| `reminders` | `GET …/contacts/{c}/reminder-occurrences?per_page=100` + `GET …/contacts/{c}/reminders?per_page=100` | Reminders block, Reminders fact |
| `relationships` | `GET …/contacts/{c}/relationships?per_page=100` (every page) + `GET /relationship-types?per_page=100` (every page) | Immediate family block, Relationships tab and its count |
| `groups` | `GET …/contacts/{c}/groups` | Groups block |
| `timeline` | `GET /vaults/{v}/life-events?contact={c}&slice=past&per_page=5` | Timeline block |

All six start together when the page opens (`withTaskGroup`, as `DashboardViewModel.loadSections`).
One failing leaves the others (FR-013). A part made of two requests succeeds only if both do.

**Rationale**: these are the endpoints the web's blocks are built on, and the only ones the API offers.
The dashboard's pattern (one state, one copy row and one freshness date per part) is already tested.

**Alternatives considered**: one request for everything (no such endpoint; the constitution forbids
working around one). Loading a tab's data only when chosen: Overview needs four parts at once, and the
tabs and quick actions need `pages` first; only Relationships could wait, and Immediate family needs
the same data.

**Request budget**: 8 to 9 requests an open; the limit is 60 a minute per user. A 429 makes the parts it
hits `failed` with Try again (`AuthError` already maps it) and never ends the session.

## R2: Reminders: which dates, and how often they repeat

**Decision**: as Android (R2). One occurrences request without `category`; keep the dates whose
`category` is `overdue`, `today` or `upcoming` with no `answer` and no `cancelled_reason`. The
segments are the web's All, Overdue, Today, Upcoming (All is the three together). The repeat line
comes from the reminder the date belongs to (`reminder` id → `cadence` and `interval` of
`…/contacts/{c}/reminders`), worded as the web words it ("Once", "Every month", "Every 3 months").
The "Reminders" fact counts the overdue and today dates still waiting for an answer. The existing
`ReminderDateResource` is extended with `answer` and `cancelled_reason` rather than duplicated.

**Rationale**: the web's four filters and its count; a date only carries its reminder's id.

**Alternatives considered**: one request per category (three requests against the 60/min budget).

## R3: Template pages: draw what the instance says, format nothing

**Decision**: keep the `pages` answer as `ContactPages` (pages → sections → fields → rows), each
field's `type` kept as the instance's **raw string**, with `value`, `is_hidden`, `file.name`, and,
for `phone` and `email` fields only, `input.value` (the raw number or address). The page shows `value`
as received, line breaks kept (addresses). A file field shows the file's name. A repeating field shows
its rows in order, each with its sub-fields. A field with no value, no file and no row reads "Not
recorded"; a hidden one reads "Hidden" with an eye-slash symbol (said in words). `input` is not kept
for other types (editing is out of scope). `rows[].id` is an integer in the answer and is kept as a
string.

A tab's count is its number of filled fields (a value, a file or at least one row), shown only above
zero: the web's `pages()` count.

**Rationale**: the instance writes every value in the person's formats and language
(`FieldValueFormatter`). A raw `type` means a type added later still shows its label and text (Story 3,
scenario 4). Dividers, headings and help are left out by the API.

**Alternatives considered**: a Swift enum of field types with a view per type: it duplicates the
server's formatter, and a new type would need an `unknown` case anyway. The only type-specific
behaviour kept is making phones, emails and links tappable (FR-010 of the template pages, R5).

## R4: Immediate family from relationships

**Decision**: as Android (R4), a pure function `immediateFamily(of:relationships:types:)` mirroring
the web's scopes (`Contact::scopeParentsOf`, `scopeChildrenOf`, `scopeCurrentPartnersOf`):

- **Parents**: type with `system_behavior == "genealogy_parentage"`, the contact as `contact_b`; the
  parent is `contact_a`.
- **Children**: the same type, the contact as `contact_a`.
- **Current partners**: type with `system_behavior == "romantic"` and `status == "current"`; the other
  side.

Each group keeps the instance's order and is left out when empty; all three empty shows the web's
empty line. A person with `is_partial == false` is a contact of the vault and opens their page; a
partial one is shown and opens nothing.

The Relationships tab lists every relationship grouped by `relationship_type.name`, current ones
first within a group, each with the other person's face (initials), name and role (the other side's
`role`); an ended one says "Ended". Its count is the total.

**Rationale**: the relationship names its type, not its behaviour; `system_behavior` comes from
`/relationship-types` and, unlike names, is not translated nor renamed.

**Missing from the API**: the age of each linked person; family rows show none until it comes.

## R5: Quick actions and tappable values

**Decision**: a pure function `reachableBy(_ pages:)` walks pages → sections → fields → rows in order
and returns the first `input.value` of a non-hidden field of type `phone` and of type `email`. call
opens `tel:`, message `sms:`, mail `mailto:`, built by a pure function that percent-encodes the value
and refuses an empty one. The screen opens them with SwiftUI's `openURL` action, whose completion says
whether an app accepted it; on `false` the route calls `viewModel.noAppFor(action)`, which sets a
one-time alert-free message ("No app on this iPhone can do this."), shown as an inline notice and
announced. `tel:` makes iOS ask before calling (Story 4, scenario 1). An action with nothing to use is
left out. "event" is inactive (FR-011).

On a template page, a field of type `phone`, `email` or `url` whose `input.value` is known is a
`Link` (same URL builder; `url` only for `http`/`https`), so VoiceOver reads it as a link.

**Rationale**: `input.value` is the raw number without the formatter's label ("+1 570 555 0162 (Work)"
would break dialling). URL building is pure and unit tested; only `openURL` stays in the view.

**Alternatives considered**: a chooser among several numbers: later; the spec says the first one.
`UIApplication.canOpenURL`: needs `LSApplicationQueriesSchemes` and UIKit in a view model; `openURL`'s
answer is enough.

## R6: Offline copy: one record per contact part

**Decision**: a new model `CachedContactPart` in **`OfflineSchemaV5`**, with a lightweight stage from
V4 (a new model only) and a migration test opening a V4 store. Fields: the five sync fields, `vaultID`,
`contactID`, `part` (a `ContactPart` raw value) and `content` (the part as JSON, without any photo
address), unique on `localID`, looked up by `(vaultID, contactID, part)`. A new
`ContactPageRepository` offers `part(_:vaultID:contactID:)` (ask, then keep), `cachedPart(...)`
(read the copy) and `forget(vaultID:contactID:)` (a 404 on `contact`). `ContactRepository.forget(vaultID:)`,
already called when a vault is gone, also deletes the vault's contact parts, so a vault's copy leaves
in one place. Session end and the 30-day limit erase the whole store, unchanged.

**Rationale**: the pattern of `CachedDashboardSection` (server-computed content, never edited here,
kept as JSON). Each part has its own freshness, so the page's `staleSince` is the oldest part shown
from the copy, as on the dashboard.

**Alternatives considered**: one record for the whole contact (loses per-part freshness, rewrites
everything when one part answers). A normalised schema of pages, sections and fields: much more code
for a copy that is only read whole. Reusing `CachedContact` (People's rows) for the header: it lacks
age, archived, template and categories, and would couple People's list positions to this page.

**Growth**: one set of rows per contact opened, a few KB each, until the session ends or 30 days pass.
No cap until needed (Principle I).

## R7: Navigation

**Decision**: a new `VaultsDestination.contact(ContactDestination)` (`vaultID`, `contactID`), pushed
on the vaults' `NavigationStack`:

- from a People row (`PeopleScreen` gains `onOpen(ContactRow.ID)`; `PeopleRowView` becomes a button
  with a chevron-free row, as iOS lists open people);
- from a Search result, with the result's own vault (a search over every vault finds people
  elsewhere);
- from an Immediate family or Relationships row that is a contact of the vault, which pushes another
  `ContactDestination`, so Back walks back through the people opened.

The page hides the system navigation bar and draws the design's floating top bar (as the vault does),
whose back button pops. Its label is "Back" with the previous screen's name as hint when known; it
does not say "Back to People", because below can be People, Search or another contact (FR-002 allows
"where the person came from"). The edge swipe still pops (the bar is hidden, not the stack), and the
escape gesture pops too.

The page draws the vault's `VaultTabBarView` with People selected, as the design does. People pops to
the vault (which is on People, or Search's vault); Dashboard pops to the vault and selects its
Dashboard tab: `VaultDestination.tab` is written back into the path, and `VaultRoute` follows a change
of its `tab` input with `.onChange`. A pure function `VaultsPath.back(to:on:)` computes the new path
and is unit tested with the existing `VaultDestinationTests`.

**Rationale**: typed destinations on the one existing stack, no new library; the tab bar the design
draws stays usable.

**Alternatives considered**: pushing the page inside `VaultRoute` over its tabs: the vault's
`NavigationStack` is the list's, and a second stack would break the escape gesture and Back. A
`TabView`: the app already chose a plain row (007, R8).

## R8: Selected tab and reminders filter

**Decision**: the selected tab (`.overview`, `.page(id)`, `.relationships`) and the reminders filter
are in the view model's state, so they survive the tab bar being redrawn and the page being covered by
another contact. A selected page missing from a new `pages` answer falls back to Overview. They are not
restored after the system ends the app (no screen of the app restores its state yet).

## R9: Inactive write controls

**Decision**: Edit, More options, Add (Reminders, Immediate family, Groups), Add life event, the event
quick action, "I remembered" / "I forgot", "See the whole timeline" and the tab bar's "Add somebody"
are real `Button`s with `.disabled(true)` and an empty action, as the vault's unfinished buttons are
(`VaultTopBarButton` without an action). VoiceOver reads them as dimmed; they keep 44 pt targets and
their colour still meets 3:1 for the control and 4.5:1 for text when dimmed, as the existing disabled
buttons do.

**Rationale**: the clarification (2026-12-03) follows Android: shown but inactive.

## R10: Look: the iOS frame with the app's components

**Decision**: follow the iOS frame of `Contact.dc.html` with what the app has:

- `Color.groupedPage` background, `Color.groupedCard` cards with the dashboard's corner radius,
  `Color.groupedMuted` secondary text;
- `FaceView` at 104 pt with the star badge (`star.fill` on the system orange, ringed in
  `groupedPage`), photo through `AvatarRepository` as elsewhere;
- the floating top bar from `VaultTopBarView`'s pieces (`floatingCircle`, `floatingCapsule`,
  `FloatingButtonStyle`), which follow Reduce Transparency;
- quick-action tiles: `Color.groupedCard` rounded rectangles, SF Symbols `phone.fill`, `message.fill`,
  `envelope.fill`, `calendar.badge.plus`;
- the design's blue for actions (tiles, block actions, links in values, "With" names) becomes one new
  colour set, `Colors/Action`, the theme's first accent: the system blue `#007AFF` reaches only about
  4.0:1 on white, so light uses a darker blue and dark a lighter one, each measured at 4.5:1 on
  `groupedCard` and `groupedPage` (values fixed in the implementation with the contrast check of
  `docs/accessibility.md`). Disabled actions use `Color.groupedMuted`;
- pill tabs in a horizontal `ScrollView` with `ScrollViewReader` keeping the selected one visible;
  selected filled `Color.ink` with `Color.page` text, others `Color.groupedCard`;
- reminders filter: the segmented `Picker` People uses;
- block headings: `.title2.bold()` with the action on the trailing side (`.borderless` button); with
  accessibility text sizes, the action goes under the heading (as `PeopleRowView` switches layout);
- rows inset like the design (face or tinted round icon, then content with a hairline separator), as
  the dashboard's sections draw theirs;
- `StaleNoticeView` under the header, `RelativeTime` for "16 years ago" and "yesterday".

Template sections are cards with their title as a heading; no icon until the API gives one.

**Rationale**: earlier screens already map the design system's tokens and measured contrasts; new
views are only written where none exists (facts row, tab pills, field row, year caption).

## R11: Wording

**Decision**: reuse the web's English strings and `lang/fr_FR.json` translations: Overview,
Relationships, Reminders, Immediate family, Parents, Children, Current partner, Groups, Timeline, All,
Overdue, Today, Upcoming, Nothing overdue, Nothing today, Nothing coming up, "No reminders about :name
yet", Last in touch, never, none waiting, ":count awaiting an answer", Template, Not recorded, "This
page has no sections yet. What it asks about :name is decided on the template.", Left, Since, Once,
Weekly / Monthly / Yearly with their interval forms, ":count year old", You, Partial contact, Archived,
Edit contact, Add, I remembered, I forgot. Strings the web lacks (quick action captions, "Hidden",
the no-app message, "Back", the not-found line) are new, in both languages, with Android's English
where Android has it. Plurals go through the String Catalog. Field values come written by the
instance; reminder dates, years and membership dates the app writes itself use `Date.FormatStyle`
with the person's locale.

## R12: Contact not found

**Decision**: a 404 on `contact` makes the whole page `notFound` ("This contact can't be found. It may
have been deleted.", with Go back) and forgets the contact's parts. 404s on other parts are ignored
once the contact is not found. A 404 on `groups` alone means groups are switched off on the instance
(`flag:groups`): the block is `unavailable` and hidden.

## R13: Photos

**Decision**: as elsewhere, photos are never kept: the header face and the family rows ask
`AvatarRepository` with `.task(id:)` once the `contact` part is the instance's answer
(`DashboardUiState.face(of:in:)` rule). Relationship people carry no photo address in the API; they
show initials.
