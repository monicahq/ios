# Feature Specification: A contact's page

**Feature Branch**: `2026-12-03-contact-view`

**Created**: 2026-12-03

**Status**: Draft

**Input**: User description: "i now want to be able to visualize a contact, based on this design
(Claude Design project, page `Contact.dc.html`). Match how it looks, using this codebase's own
components and conventions. It's important to consider that everything here (tabs, fields, etc...)
are based on templates, so it can be tricky to render."

**Builds on**: `specs/007-contacts-list` (People rows, faces, the vault's floating tab bar) and
`specs/008-contact-search` (search results), whose rows open nothing yet. This feature is the screen
they open. Also `specs/004-offline-reading` (the offline copy) and `specs/005-vaults-list-details`
(faces, relative times).

**Design reference**: page `project/Contact.dc.html` of the design canvas, frame "iOS · Contact"
("12 Contact iOS"). On a grouped grey background, under a floating glass top bar (round back button
"Back to People", "Edit", round "More options"):

- a large face (picture, else initials on the contact's colour) with an orange star badge for a
  favourite; the name as a large bold title; a grey line under it ("58 years old · Family");
- four quick actions in white rounded tiles: call, message, mail, event;
- a white rounded card of facts, one per row, label above value (birthday, last in touch, template);
- a sideways-scrolling row of pill tabs, the selected one filled black: "Overview", the template's
  pages with their counts ("General 4", "Ways to connect 4", "Information 2"), "Relationships 14";
- on Overview, four blocks, each with a large bold heading and a blue action on its right:
  **Reminders** ("Add", a segmented control All / Overdue / Today / Upcoming, rows with title, a red
  "Overdue" pill, "01/12/2026 · yesterday · Every month", "I remembered" / "I forgot" under an
  overdue one, "Nothing due today" when empty); **Immediate family** ("Add", uppercase captions
  Parents / Children / Current partner, rows with face, name, age with a gift icon, chevron);
  **Groups** ("Add", name, "Since 22/09/1994" or "04/11/1999 to 06/05/2004", "Left");
  **Timeline** ("Add life event", "2009 · 2 entries" captions, rows with a tinted round icon, title,
  date, place, note, "With Jack, Erica, Monica", then "See the whole timeline");
- the vault's floating tab bar with People selected, beside the round "Add somebody" button.

The Android frame of the same page is not in scope.

**Web app reference**: `resources/views/app/vaults/contacts/show.blade.php` and its partials
(`_facts`, `_page`, `_section`, `_reminders`, `_immediate-family`, `_group-memberships`,
`_timeline-section`, `_relationships`), `app/ViewModels/Vaults/ContactViewModel.php` (`pages()`:
Overview, the template version's pages with the count of filled fields, Relationships;
`headerFacts()`; `birthdayLine()`), `ImmediateFamilyBlock`.

**API today** (`/api/v1`): `GET vaults/{vault}/contacts/{contact}` (name, initials, colour, picture,
favourite, partial, archived, Me, age, template name, last in touch);
`GET vaults/{vault}/contacts/{contact}/pages` (added to Monica on 2026-12-03, #8120: every page of the
contact's template version, its sections, and each field with its value as the web page writes it,
`is_hidden` for a sensitive one the token may not read, rows for a repeating field, the file for a
file field; dividers, headings and help texts left out); `…/reminder-occurrences` and `…/reminders`;
`…/relationships` with `relationship-types` (their system behaviour tells parents, children and
partners apart); `…/groups` (only where groups are switched on);
`GET vaults/{vault}/life-events?contact=`.

**Same feature on Android**: `../android/specs/009-contact-page` (pull request #18), merged. This spec
follows its scope and decisions; only the platform conventions and the design frame differ.

### How a contact page is built (templates)

Nothing below the header is fixed by the app. Every contact renders from **one published version of
a template**, chosen per contact. That version decides:

- the **tabs** (the template's *pages*, with their labels and order), between the fixed **Overview**
  tab first and the fixed **Relationships** tab last, as the web does;
- on each page, the **sections** in order, each with a title (its own override or the section's
  name);
- in each section, the **fields** in order, each with a label and a type among: text, textarea,
  number, boolean, url, email, phone, select, multiselect, radio, date, recurring date, duration,
  relation, file, image, avatar, address, repeater (rows of sub-fields);
- which fields are **sensitive** (hidden unless the session may read them).

Two contacts of one vault can therefore show different tabs, sections and fields, and a contact
stays on its version until somebody moves it. The app draws whatever the version says, without
knowing any page, section or field in advance.

The instance writes each value the way the web page shows it (dates in the person's format, a choice
by its label, an address on its lines...), so the app shows that text and never formats a field
itself. This is what lets it draw a field type it has never seen.

**API additions still needed** (small, added to the Monica API first, see Assumptions): the pages
answer does not say which fields are highlighted, nor a section's "collapsed by default", and the
relationships answer gives no age for the people linked. Until it does, the facts card shows no
highlighted field, every section is open, and family members show without their age.

## Clarifications

### Session 2026-12-03

- Q: The API could not read a contact's template content. How is this feature scoped? → A: The Monica
  API was updated (#8120): `GET /vaults/{vault}/contacts/{contact}/pages` gives the pages, sections
  and fields with their values. Do what Android pull request #18 did: every tab is in scope.
- Q: Do "I remembered" / "I forgot" answer the reminder? → A: Only if Android did. Android shows them
  inactive, so they are shown but inactive here too, with every other write control.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Open a contact and see who they are (Priority: P1)

From People (or a search result), the person taps a row. The contact's page opens, People still
selected in the tab bar, under the floating top bar (back button "Back to People", Edit, More
options). The header shows the face: the picture when there is one, else the initials on the
contact's colour, with a star badge when the contact is a favourite; the name as the page's heading;
and a line such as "58 years old · Basic contact" (the age when known, then the template name).
"You", "Partial contact" and "Archived" show when they apply.

Under the header, a facts card lists, one per row, label above value: the template's highlighted
fields once the API says which they are (as many as the web shows, "Not recorded" when empty),
"Last in touch" ("16 years ago", or "never"), "Reminders" ("none waiting" or "2 awaiting an answer")
and "Template" with its name.

Edit and More options are shown but inactive: they look and are announced as unavailable, and do
nothing.

**Why this priority**: Looking somebody up right before seeing them is the main reason to open
Monica on a phone. Without this, People rows lead nowhere.

**Independent Test**: In a vault holding Chandler Bing, favourite, born 08/04/1968, on the "Basic
contact" template: tap his row; the page shows "Chandler Bing", the star, "58 years old · Basic
contact", and the facts card with his last in touch, reminders and template.

**Acceptance Scenarios**:

1. **Given** People lists Chandler, **When** his row is tapped, **Then** his page opens with his name
   as the heading and People selected in the tab bar.
2. **Given** a search result for Chandler, **When** it is tapped, **Then** the same page opens.
3. **Given** the page, **When** back is tapped (button or edge swipe), **Then** the screen the person
   came from shows again as it was (scroll position, search and filter kept).
4. **Given** a contact with no known age, **When** the page opens, **Then** the line shows the
   template name alone.
5. **Given** a contact with no picture, **Then** the initials show on the contact's colour, as on
   People.
6. **Given** a contact deleted, or moved out of the vault, since People was loaded, **When** the row is
   tapped, **Then** the page says the contact cannot be found and offers to go back.

---

### User Story 2 - Read the Overview: reminders, family, groups, timeline (Priority: P1)

Under the facts card, the row of tabs starts with **Overview**, selected. Overview shows, in this
order, the blocks the web shows there, each with its heading and its action on the right:

- **Reminders**: a segmented control All, Overdue, Today, Upcoming; each reminder with its title, its
  date and how far it is ("01/12/2026 · yesterday"), how often it repeats ("Every month", "Once"),
  and an "Overdue" pill when it is. "Nothing due today" (or the web's line for the chosen filter)
  when none match.
- **Immediate family**: the contact's parents, children and current partners, as the web groups them
  (captions "Parents", "Children", "Current partner"), each with face, name, and, once the API gives
  it, age. Tapping one opens their page when they are a contact of the vault.
- **Groups**: each group the contact belongs or belonged to, with when ("Since 22/09/1994",
  "04/11/1999 to 06/05/2004") and "Left" for a past membership.
- **Timeline**: the contact's life events, newest first, grouped by year with their count
  ("2009 · 2 entries"), each with its icon, title, date, place, note and who else took part ("With
  Jack, Erica, Monica"), and "See the whole timeline" when there are more than the ones shown.

A block with nothing in it says so in the web's words instead of disappearing. Each block's action
(Add, Add life event, See the whole timeline) and the reminders' "I remembered" / "I forgot" are shown
but inactive.

**Why this priority**: Overview is the default tab and what the web shows first: what is coming up
and who surrounds the person.

**Independent Test**: For Chandler, with one overdue and three upcoming reminders, two parents, two
children, a partner, three groups and five life events: Overview shows the four blocks as above;
choosing "Overdue" leaves only the overdue reminder.

**Acceptance Scenarios**:

1. **Given** the page, **When** it opens, **Then** Overview is the selected tab.
2. **Given** reminders, **When** a segment is chosen, **Then** only matching reminders show and the
   segment is marked selected.
3. **Given** a family member who is a contact of the vault, **When** tapped, **Then** their own page
   opens; their row carries a chevron.
4. **Given** a family member known only by name (no record), **Then** their row shows, without a
   chevron, and opens nothing.
5. **Given** a contact with no life events, **Then** Timeline says so in the web's words.
6. **Given** an instance where groups are not switched on, **Then** the Groups block is not shown.

---

### User Story 3 - Read the template's pages (Priority: P2)

After Overview, the tabs list the pages of the contact's template version, in its order, each with
its label and, as on the web, the number of fields filled when there are some ("General 4", "Ways to
connect 4"). The last tab is **Relationships**, with the number of relationships. The tab row scrolls
sideways when the tabs do not fit.

Choosing a template page shows its sections in order, each as a white rounded card headed by its
title, listing its fields: the label, then the value exactly as the instance writes it (dates in the
person's format, a choice by its label, an address on its lines, a relation by the linked name). A
repeating field (phone numbers, addresses...) shows each of its rows. A file, image or avatar field
shows the file's name. An empty field says "Not recorded", as the web does. A sensitive field the
session may not read says it is hidden. A page with no sections shows the web's line ("This page has
no sections yet. What it asks about Chandler is decided on the template.").

The Relationships tab lists every relationship of the contact, grouped by category, each with the
other person's face, name and role.

**Why this priority**: This is everything written about the person, and what differs most between
contacts.

**Independent Test**: Two contacts of one vault on two templates (one with pages General and Ways to
connect, the other with a single page Work): each shows its own tabs and sections; a phone and an
email field show their values; a date field shows in the person's format.

**Acceptance Scenarios**:

1. **Given** a contact on a template with three pages, **Then** the tabs are Overview, the three
   pages in the template's order, then Relationships.
2. **Given** two contacts on different templates or versions, **Then** each shows the tabs and
   sections of its own version.
3. **Given** a template page tab, **When** chosen, **Then** its sections and fields show, in the
   version's order.
4. **Given** a field type the app does not know (added later on the instance), **Then** its label
   shows with the value as the instance writes it, and the page still works.
5. **Given** a repeating field with three rows, **Then** the three rows show, in the stored order.
6. **Given** a sensitive field the session may not read, **Then** its label shows with a hidden mark
   and no value.
7. **Given** a related person who is a contact of the vault, **When** tapped on the Relationships tab,
   **Then** their page opens.

---

### User Story 4 - Reach the contact in one tap (Priority: P3)

Under the header, the quick actions of the design: **call**, **message**, **mail**. Each uses the
first phone number or email address the contact holds, in the template's order, and hands it to the
iPhone's own app (Phone, Messages, Mail). An action the contact has no value for is not shown. The
design's fourth action, **event**, adds a life event: it is a write, shown but inactive.

**Why this priority**: A phone-only convenience; it needs the template values (phone and email
fields), so it comes with or after Story 3.

**Independent Test**: A contact with a phone but no email: call and message show, mail does not;
call offers to call the number.

**Acceptance Scenarios**:

1. **Given** a contact with a phone number, **When** call is tapped, **Then** the iPhone offers to call
   that number, nothing dialled without the person confirming.
2. **Given** a contact with several numbers, **Then** the first, in the template's order, is used.
3. **Given** no app can handle the action (no Mail account, an iPhone without Messages), **Then** the
   page says so instead of doing nothing.

---

### User Story 5 - Read a contact offline (Priority: P2)

A contact page opened online is kept on the phone (Principle VIII). Opened offline, it shows that
copy, every tab already loaded included, with the line used elsewhere saying it is not up to date and
since when. Online, the copy shows at once and is replaced by the instance's answer.

**Why this priority**: Looking somebody up right before meeting them often happens without network.

**Independent Test**: Open Chandler online, go offline, relaunch and open him from People: his
header, facts, Overview and the tabs loaded before show, with "Not up to date. Last updated…".

**Acceptance Scenarios**:

1. **Given** a contact opened online, **When** opened offline, **Then** the copy shows with the line
   and its date.
2. **Given** a contact never opened on this phone, **When** opened offline, **Then** the connection
   error shows, with a retry.
3. **Given** a tab or block never loaded online, **When** shown offline, **Then** that part alone
   shows the connection error; the rest of the page stays.
4. **Given** the session ends, **Then** every kept contact copy is erased with the rest.

---

### Edge Cases

- A contact whose template was renamed: the template name shows as the instance writes it.
- A contact moved to another version while the page is open: the next load shows the new tabs; a
  selected tab that no longer exists falls back to Overview.
- Very long names, labels and values wrap; nothing is cut at the largest text size, including the
  accessibility sizes.
- A contact with dozens of tabs: the tab row scrolls; every tab stays reachable with VoiceOver, Switch
  Control and a keyboard.
- A section of a hundred repeater rows: every row the instance answers shows; the page scrolls.
- An image or file field: shows the file's name; opening or previewing files is out of scope.
- The Me contact: same page, with "You".
- Partial contacts (opened from a relationship): same page, with "Partial contact".
- The instance refuses the session: the usual sign-out flow, as on other screens.
- A family member, group or life event pointing at a contact of another vault: shown, never opened.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Tapping a row of People, a search result, or a family member or related person who is a
  contact of the vault MUST open that contact's page, People staying selected in the tab bar.
- **FR-002**: The page MUST show the design's floating top bar with a back button labelled "Back to
  People" (or to where the person came from), Edit and More options.
- **FR-003**: The header MUST show the picture or the initials on the contact's colour, a favourite
  star when the contact is a favourite, the name as the page's heading, the age when the instance
  gives it and the template name, and "You", "Partial contact" and "Archived" when they apply.
- **FR-004**: The facts card MUST list the template's highlighted fields (once the API exposes them),
  then Last in touch, Reminders (count awaiting an answer) and Template, with the web's wording.
- **FR-005**: The tabs MUST be Overview first, then the pages of the contact's own template version in
  its order and with its labels, then Relationships; each tab shows a count where the web does.
- **FR-006**: The app MUST NOT assume any page, section or field: everything below the header except
  Overview and Relationships MUST come from the contact's template version as the instance answers it.
- **FR-007**: Overview MUST show the Reminders, Immediate family, Groups and Timeline blocks, with the
  content, filters, empty lines and wording of User Story 2.
- **FR-008**: A template page MUST show its sections in order with their titles, and each field with
  its label and the value text the instance gives, never re-formatted by the app; repeating fields
  show every row; file fields show the file's name; a type the app does not know MUST still show its
  label and the instance's text.
- **FR-009**: Sensitive fields the session may not read MUST say the value is hidden, never show it.
- **FR-010**: Quick actions call, message and mail MUST hand the contact's first phone number or email
  to the iPhone's own app, and MUST be absent when the contact holds no such value.
- **FR-011**: The design's write controls (Edit, More options, Add, Add life event, the event quick
  action, "I remembered" / "I forgot", "Add somebody") and "See the whole timeline" MUST be shown but
  inactive: drawn as unavailable, announced as dimmed by VoiceOver, and doing nothing when tapped.
- **FR-012**: The page MUST be readable offline under Principle VIII: the last copy of each part loaded
  shows with "Not up to date. Last updated…", is replaced when the instance answers, is removed when
  the instance says the contact no longer exists, and is erased with every other copy when the
  session ends. No exception is used.
- **FR-013**: Loading, error (with retry) and "not found" states MUST be shown for the whole page, and
  each tab and Overview block MUST show its own loading and error without blanking the others.
- **FR-014**: Every text MUST be in English and French, reusing the web's wording and its French
  translations where they exist; dates and numbers the app writes itself follow the person's locale.
- **FR-015**: The page MUST meet the constitution's Principle VII: the name is a heading and each block
  and section title a heading; tabs and segments are announced with their selected state; the
  favourite star and the badges are read in words; every touch target is at least 44 by 44 pt;
  nothing relies on colour alone ("Overdue" is a word); every action has a non-gesture alternative;
  the floating bars respect Reduce Transparency and stay readable in light and dark.
- **FR-016**: The page MUST follow the design's iOS frame using the app's existing theme, faces,
  rounded cards, floating bars and "not up to date" line: grouped background, large face, large bold
  title, quick-action tiles, white rounded cards, pill tabs with the selected one filled, large bold
  block headings with their action on the right, in light and dark.
- **FR-017**: Opening a contact MUST NOT change anything on the instance (reading is not logged as a
  consultation, per the API).

### Key Entities *(include if feature involves data)*

- **Contact**: the person shown: name, picture or initials and colour, favourite, partial, archived,
  is it the Me contact, age, last in touch, template name and the template version it renders from.
- **Template version**: the published version a contact renders from; holds the pages.
- **Page**: a tab of the template: label, order, sections; plus the fixed Overview and Relationships.
- **Section**: a block on a page: title, fields in order.
- **Field**: label, type, sensitive, hidden, and the value this contact holds as the instance writes
  it; a file for file fields; rows of sub-fields for repeating fields.
- **Reminder occurrence**: title, date, how far, how often, overdue or not, answered or not.
- **Relationship**: the other person (contact of the vault or name only), their role, its category
  (immediate family among them).
- **Group membership**: group name, from and to dates, left or not.
- **Life event**: title, date, place, note, icon, the people who took part.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From People, a person reaches any contact's details in one tap, and the header shows in
  under 1 second when a copy is kept on the phone.
- **SC-002**: Two contacts on two different templates each show exactly the tabs, sections and fields
  of their own template version, with no tab or field missing or invented, for every field type the
  API lists.
- **SC-003**: A contact opened once online can be read offline after a relaunch, with the line saying
  it is not up to date.
- **SC-004**: Every value shown reads the same as on the web page of the same contact, in English and
  in French.
- **SC-005**: The Accessibility Inspector audit reports no issue, and the page can be read and
  navigated entirely with VoiceOver, including every tab and segment, at the largest text size.

## Assumptions

- Only the iOS frame of the design is followed; the vault's floating tab bar stays as People shows
  it, with People selected.
- The design's sample data (Chandler Bing) is illustrative; labels, tabs and blocks come from the
  instance. The line under the name is the age and the template name, as on Android; the design's
  "Family" (a category) is sample text.
- Dependency: the Monica API's pages answer gains, before the parts that use them are built,
  `is_highlighted` per field (facts card) and `is_collapsed_by_default` per section, and the
  relationships answer the age of each person. Until then those parts fall back as described above;
  nothing is guessed from the values.
- Dividers, headings and help texts are left out by the API and are not drawn.
- Loans, profiles, the family tree, version history, share links, merge, vCard and Markdown exports
  (web extras) are out of scope.
- Fields are read, never edited, in this feature; editing a section, answering a reminder and adding
  anything are later features.
- The reminders block uses the contact's reminder dates with the web's four filters (All, Overdue,
  Today, Upcoming); past answered ones ("history") are out of scope.
- Groups exist only on instances where they are switched on; the block hides otherwise.
- A copy kept offline is per instance and account, encrypted and erased as specified in
  `specs/004-offline-reading`.
