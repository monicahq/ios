# Feature Specification: Every field type on a contact's template pages

**Feature Branch**: `2026-12-04-contact-pages`

**Created**: 2026-12-04

**Status**: Draft

**Input**: User description: "On doit pouvoir maintenant afficher dans la fiche d'un contact l'ensemble
des informations suivantes : les différentes pages d'un template ; quand on clique sur une page, voir
les sections, et dans chaque section, les champs. On supporte beaucoup de types de champs, il faut
pouvoir les représenter tous (sans le symbole violet de type "Text", affiché uniquement à titre
indicatif dans le design). Design : Claude Design project, page `Contact tab.dc.html`, reproduire son
aspect avec les composants et conventions de ce codebase. Monica vient d'être mis à jour avec les
derniers changements de l'API (voir PR monicahq/monica#8129)."

**Builds on**: `specs/009-contact-view` (merged, #16). That feature already shows the template's pages
as tabs, and on each page its sections and fields, but every field the same way: its label above the
value as one line of text, a phone, email or web address as a link, a file by its name, a repeating
field as nested rows, "Not recorded" when empty. This feature gives **each field type its own look**,
as the design draws it, and adds the template's layout elements (headings, dividers, help texts).
Also `specs/004-offline-reading` (the offline copy).

**Design reference**: page `project/Contact tab.dc.html` of the design canvas, frame "iOS · Contact tab
(read)" ("14 Contact tab iOS"). The purple monospace tags beside each label (`text`, `date`,
`heading`, `divider`, `help`, `avatar`...) only name the field type for the reader of the design; they
are **not** drawn in the app. The Android frame of the same page is not in scope.

What the frame shows, on the grouped grey background under the contact header and the pill tabs
(the "General" page selected):

- each **section** as a large bold title above a white rounded card; inside the card, one row per
  field, label in small grey above the value, rows separated by thin inset lines;
- a **help text** in small grey under a card ("Tap a number to call, an address to get directions.");
- a **divider** as a thin line across the page between two blocks;
- by type:
  - **text, select, radio, number, duration, date, recurring date**: the value as plain text
    ("Chan Chan Man", "Male", "183 cm", "1 h 30", "08/04/1968", "14 June", "1987"); a date that drives
    a **reminder** carries an orange bell after it;
  - **textarea**: the text on all its lines;
  - **boolean**: "Yes" or "No"; "Not set" in a lighter grey when unanswered;
  - **phone, email, url**: the value in blue, tappable (call, write, open); the label of a phone,
    email or address is its own label in lower case ("mobile", "work", "personal", "home") instead of
    the field's label when it has one;
  - **multiselect**: each chosen option as a grey pill, wrapping on several lines;
  - **address**: its lines one under the other, in blue, tappable (directions);
  - **relation**: a row with a round face (initials on the contact's colour) for a contact, or a
    rounded square with an organisation icon for another record, the name, a grey line under it
    ("Contact · Personal", "Organization") and a chevron;
  - **file**: a document tile with the file's extension ("PDF", "DOC") in a colour, the file name, a
    grey line with its kind and size ("PDF · 240 KB"), a chevron;
  - **image**: a grid of three square thumbnails with rounded corners; tapping one opens it full
    screen on black with a round close button, its caption and "1 of 3";
  - **repeater**: each row as a light grey rounded box with a bold title and its sub-fields in two
    columns, label above value ("Flu": Date 12/10/2026, Dose 1, Clinic Westchester Medical, Next dose
    Every year);
  - **avatar**: the contact's picture (shown in the header, see Assumptions);
- an **empty page**: a file icon in a white rounded square, "Nothing in General yet", "Fields you fill
  in for Chandler appear here. Empty fields stay hidden.", and an "Add Details" button.

**Web app reference**: `resources/views/app/vaults/contacts/_page.blade.php`, `_section.blade.php`,
`_field-rows.blade.php`, the `x-field-value` component (one rendering per type, with the reminder
mark), `app/Enums/FieldTypeEnum.php` (the 22 types: 19 that hold a value, plus divider, heading, help),
`app/Helpers/FieldValueFormatter.php` (how each value is written).

**API** (updated by monicahq/monica#8129, merged 2026-12-04, changelog `2026-12-04`):
`GET vaults/{vault}/contacts/{contact}/pages` (`ContactPagesResource`) gives, per field, `type`,
`label`, `is_hidden`, `stores_value`, `help_text`, `value` (the web's text), `input` (the raw value:
a choice's id, the address parts, a relation's id, a phone/email/address `label_wording`), and now:

- dividers, headings and help texts **in their place**, with `stores_value: false` and no value;
- `choices`: the chosen labels of a multiselect, in their list's order;
- `address_lines`: an address as its lines;
- `reminder`: the text of the reminder a date drives, in the contact page's words (null inside a
  repeater row and when none);
- `record`: for a relation, `type` (`contact` or `entity`), `id`, `name`, and for a contact
  `initials`, `avatar_colour`, `is_partial`, for another record `entity_type` (its kind, singular);
- `file`: `id`, `name`, `url`, and now `mime_type`, `size` (bytes) and `content`, the address of the
  new `GET vaults/{vault}/contacts/{contact}/files/{file}/content`, which returns the file's bytes to
  a token (a sensitive field's file needs the sensitive fields scope; behind the `file-upload` flag);
- `rows` for a repeater, its sub-fields now including layout fields too.

A hidden sensitive field carries none of these details. **Still not in the API**: the words of a
phone, email or address's own label when it comes from the label list (`input` gives only
`label_id`), and the value without that label (added to Monica first, plan research R2); a related
contact's picture (its initials and colour are given), an image thumbnail (the full image comes from
`content`), and a related record's icon (only its kind's name). The app does without them (see
Assumptions); nothing is guessed from the text.

**Same feature on Android**: none yet (`../android/specs` stops at `010-add-contact-reminder`).

## Clarifications

### Session 2026-12-04

- Q: Does a field with no value stay on the page ("Not recorded", as the web and spec 009 do) or is
  it hidden, as the design's empty page says ("Empty fields stay hidden")? → A: Kept, as the web
  does: every field of the template shows, an empty one with "Not recorded" in the lighter tone. The
  design's empty state applies only to a page with no field at all.
- Q: Do files and images open on the phone (image thumbnails and full-screen view, a file opened in
  the iPhone's preview), now that the API serves a contact's file content (monicahq/monica#8129)? → A:
  They open: an image's thumbnail and full-screen view and a file's preview are downloaded from the
  file's `content` address.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Read every simple field as the design draws it (Priority: P1)

On a contact's page, the person chooses a template page tab (for instance "General"). Its sections
show in the template's order, each a large bold title above a white rounded card. In the card, each
field is a row with its label in small grey above its value: text, select, radio, number, duration,
date and recurring date as plain text as the instance writes it; a textarea on all its lines; a
boolean as "Yes" or "No"; a multiselect as one pill per chosen option; any field left empty as "Not
recorded" in a lighter tone. A date or recurring date that drives a reminder carries a bell, announced
with the reminder's text the instance gives. A sensitive field the session may not read keeps the hidden mark of spec 009.

**Why this priority**: These are most of the fields of every template, and what the person reads
first.

**Independent Test**: A contact on a template whose "General" page holds one field of each simple
type, all filled, the birthday with a reminder: each shows as above; the birthday has the bell.

**Acceptance Scenarios**:

1. **Given** a page with three sections, **When** its tab is chosen, **Then** the three sections show
   in the template's order, each title a heading.
2. **Given** a textarea of three lines, **Then** the three lines show, none cut.
3. **Given** a multiselect with six choices, **Then** six pills show in the order of the value list,
   wrapping as needed, and VoiceOver reads the label then the choices.
4. **Given** a boolean, or any other field, left unanswered, **Then** "Not recorded" shows in the
   lighter tone.
5. **Given** a date driving a reminder, **Then** a bell follows it and VoiceOver reads the reminder's text.
6. **Given** a field type the app does not know, **Then** its label and the instance's text show, as
   plain text.

---

### User Story 2 - Reach the contact from a phone, email, web address or address (Priority: P1)

Phone numbers, email addresses, web addresses and postal addresses show in the action colour and are
tappable: a phone opens the iPhone's call prompt, an email a new message in Mail, a web address the
browser, an address Maps with directions. Each row's label is the value's own label in lower case
("mobile", "work", "home") when it has one, else the field's label. An address shows on its lines, in
the layout of its country, as the web writes it.

**Why this priority**: The phone-native gain of the page: one tap from a value to the action.

**Independent Test**: A contact with two phones ("Mobile", "Work"), an email, a website and a home
address: each row shows its label and value; tapping each opens the right app; nothing is dialled
without the person confirming.

**Acceptance Scenarios**:

1. **Given** a phone labelled "Mobile", **Then** the row label reads "mobile" and the number shows
   without "(Mobile)" appended.
2. **Given** a tap on a phone, **Then** the iPhone offers to call it; nothing is dialled without
   confirmation.
3. **Given** an address of four lines, **Then** four lines show and a tap opens Maps on that address.
4. **Given** no app can handle the action (no Mail account), **Then** the page says so instead of
   doing nothing.
5. **Given** VoiceOver, **Then** each such value is read as a link with its label and a hint of what
   it does ("Calls", "Gets directions").

---

### User Story 3 - See related people and records (Priority: P2)

A relation field shows the linked person or record as a row: for a contact, a round face (picture, or
initials on their colour, as on People), the name, a grey line saying it is a contact and of which
vault, and a chevron; for another kind of record, a rounded square with the record kind's icon, the
name and the kind ("Organization"). Tapping a contact of the vault opens their page; a record the
app cannot show yet, or a contact of another vault, shows without a chevron and opens nothing.

**Why this priority**: Links between people are central to Monica, but less frequent than simple
fields.

**Independent Test**: Chandler's "Partner" relation to Monica Geller (a contact of the vault) and his
"Employer" relation to the organisation "Ad agency": the first opens Monica's page, the second opens
nothing and has no chevron.

**Acceptance Scenarios**:

1. **Given** a relation to a contact of the vault, **When** tapped, **Then** their page opens, back
   returning to this tab.
2. **Given** a relation to a record that is not a contact, **Then** it shows its kind and does not
   react to a tap.
3. **Given** VoiceOver, **Then** the row is read as one element: label, name, kind, and "button" only
   when it opens something.

---

### User Story 4 - See repeating fields as cards (Priority: P2)

A repeater (vaccines, jobs, children...) shows, under its label, each of its rows as a light rounded
box: the row's first filled sub-field as its bold title, the other sub-fields in two columns, label
above value, each sub-field drawn by its own type's rules. Rows keep the stored order.

**Why this priority**: Used for structured history; needs the simple types first.

**Independent Test**: A "Vaccines" repeater with two rows of four sub-fields: two boxes, titled "Flu"
and "COVID-19 booster", with Date, Dose, Clinic and Next dose in two columns.

**Acceptance Scenarios**:

1. **Given** a repeater with two rows, **Then** two boxes show in the stored order.
2. **Given** the largest accessibility text sizes, **Then** the sub-fields fall into one column and
   nothing is cut.
3. **Given** VoiceOver, **Then** each box is a group read title first, then each sub-field label and
   value.

---

### User Story 5 - See the template's layout: headings, dividers, help texts (Priority: P2)

The template's layout elements show where the template puts them: a **heading** inside a section
starts a new titled card, a **divider** draws a thin line across the page, a **help text** shows in
small grey under the card it belongs to.

**Why this priority**: Gives the page the structure its author chose; depends on the API addition.

**Independent Test**: A section holding "Ways to connect" fields followed by a help text, then a
divider before the next section: the help shows under the card, the line between the two blocks.

**Acceptance Scenarios**:

1. **Given** a help text after a section's fields, **Then** it shows under that card, in the
   secondary tone, readable by VoiceOver.
2. **Given** a divider, **Then** a line shows and VoiceOver skips it.
3. **Given** a heading inside a section, **Then** the fields after it show in their own card under
   that heading, announced as a heading.

---

### User Story 6 - See files and images (Priority: P3)

A file field shows a document tile with its extension, the file name, its kind and size, and a
chevron. An image field shows a grid of square thumbnails, three per row. Tapping a file opens it in
the iPhone's preview; tapping an image opens it full screen with its caption, "1 of 3" and a close
button, swiping to the others.

**Why this priority**: Less frequent than the other types, and the only part that downloads content.

**Independent Test**: A "Lease" PDF of 240 KB and three photos: the lease tile reads "PDF",
"apartment-20-lease.pdf", "PDF · 240 KB"; three thumbnails show.

**Acceptance Scenarios**:

1. **Given** a PDF file, **Then** the tile shows "PDF", the name and "PDF · 240 KB".
2. **Given** an image opened full screen, **Then** it can be closed by the button, by a swipe down
   and by the VoiceOver escape gesture, and the person is back where they were.
3. **Given** offline, **Then** a file or image never downloaded says it is not available offline;
   the rest of the page stays.

---

### User Story 7 - Read an empty page (Priority: P3)

A page with no field at all (no sections, or sections holding no field) shows the design's empty
state: an icon, "Nothing in General yet" with the page's label, the web's line for a page without
fields (not the design's "Empty fields stay hidden", since empty fields stay shown), and the "Add
Details" button, shown but inactive as every write control (spec 009, FR-011). A section holding no
field is left out; a section whose fields are all empty still shows them with "Not recorded".

**Independent Test**: A contact whose "Work" page has no sections: the empty state shows with
"Nothing in Work yet". A page whose fields are all empty lists them, each "Not recorded".

**Acceptance Scenarios**:

1. **Given** a page with no filled field, **Then** the empty state shows with the page's label and the
   contact's name.
2. **Given** VoiceOver, **Then** "Add Details" is announced as dimmed and does nothing.

---

### Edge Cases

- A label or value much longer than the screen (job titles, URLs, file names) wraps; nothing is cut,
  at every text size including the accessibility sizes.
- A multiselect of many choices wraps onto as many lines as needed.
- A relation whose linked contact was deleted: the API gives no value; the field is empty.
- A phone written with letters or an invalid number: shown as written; tapping still offers to call
  what can be dialled, or shows it as plain text if nothing can.
- A web address without a scheme ("chandlerbing.example.com"): opened as https.
- A repeater sub-field that is itself a phone, an email or a relation: drawn and tappable by its own
  type's rules.
- A repeater row whose every sub-field is empty: shown, each sub-field "Not recorded".
- A file whose kind is unknown: a generic tile, the extension from its name when there is one.
- An image that fails to load: a neutral placeholder tile, still openable by VoiceOver with its
  caption, and a retry when opened.
- Sensitive fields inside a repeater: hidden as at the top level.
- Light and dark appearance, Increase Contrast and Reduce Transparency: every colour (blue links,
  orange bell, grey pills, file tile colours) keeps WCAG AA contrast.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Choosing a template page tab MUST show its sections in the template version's order,
  each a heading above a rounded card, and each field in the version's order, as the design's iOS
  frame draws it, using the app's existing theme, cards and faces.
- **FR-002**: Text, select, radio, number, duration, date and recurring date MUST show the instance's
  text as written, never re-formatted by the app; a textarea MUST show all its lines.
- **FR-003**: A date or recurring date that drives a reminder MUST carry a bell, read with the
  reminder's text the instance gives.
- **FR-004**: A boolean MUST show "Yes" or "No" as the instance writes them.
- **FR-005**: A multiselect MUST show each chosen option as its own pill, in the value list's order.
- **FR-006**: Phone, email, url and address MUST be tappable and hand the value to the iPhone's own
  app (call prompt, Mail, browser, Maps); their row label MUST be the value's own label in lower case
  when it has one, the value then shown without the label appended; an address MUST show on its lines
  in its country's layout.
- **FR-007**: A relation MUST show a face (contact) or the record kind's icon (other record), the
  name, the kind line, and open the contact's page only when it is a contact of the vault.
- **FR-008**: A repeater MUST show each row as a box with a title and its sub-fields in two columns
  (one column at accessibility text sizes), each sub-field drawn by its own type's rules.
- **FR-009**: Headings, dividers and help texts of the template MUST show where the template places
  them, as in User Story 5.
- **FR-010**: A file MUST show its extension tile, name, kind and size; an image field MUST show its
  images as square thumbnails, three per row. Tapping a file MUST open it in the iPhone's preview;
  tapping an image MUST open it full screen (caption, "n of N", close button, swipe between images).
- **FR-011**: A field type the app does not know MUST still show its label and the instance's text.
- **FR-012**: The app MUST read only the Monica JSON API, using the details the pages answer gives
  since monicahq/monica#8129 (`stores_value`, `help_text`, `choices`, `address_lines`, `reminder`,
  `record`, the file's `mime_type`, `size` and `content`) rather than parsing the `value` text. When
  one of these details is missing for a field (an older instance), that field falls back to spec
  009's plain text.
- **FR-013**: A field with no value MUST show "Not recorded" in the secondary tone, as the web does;
  a section holding no field and a page holding no field MUST follow User Story 7.
- **FR-014**: Sensitive fields the session may not read MUST keep spec 009's hidden mark, at the top
  level and inside repeaters, and never show or download their value.
- **FR-015**: Every write control on these pages ("Add Details", edit) MUST be shown but inactive, as
  in spec 009 FR-011.
- **FR-016**: The pages MUST stay readable offline (Principle VIII): the kept copy shows the same
  rendering; files and images never downloaded say they are not available offline; any downloaded
  file or thumbnail is kept with the offline copy's protection and erased with it.
- **FR-017**: Every text the app writes itself ("Not recorded", "Nothing in … yet", the
  empty line, file kind and size, accessibility hints) MUST be in English and French, reusing the
  web's wording and translations where they exist.
- **FR-018**: The pages MUST meet Principle VII: section titles and headings are headings; each field
  is read as label then value; links announce their action; pills, bells and tiles are read in words;
  touch targets at least 44 by 44 pt; nothing relies on colour alone; Dynamic Type up to the
  accessibility sizes with no truncation; the full-screen image view is dismissible without a
  gesture.
- **FR-019**: The design's type tags (purple monospace labels) MUST NOT be drawn.

### Key Entities *(include if feature involves data)*

- **Template page**: label, order, its sections (unchanged from spec 009).
- **Section**: title, its elements in order.
- **Layout element**: heading (text), divider, help (text).
- **Field**: label, type, sensitive, hidden, the instance's text, and per type: its own label (phone,
  email, address), address lines, chosen labels (multiselect), reminder (date), linked person or
  record (relation: name, kind, vault, face), file (name, kind, size, and its downloaded content),
  rows of sub-fields (repeater).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: All 22 field types of the web (19 holding a value, plus heading, divider, help) show on
  a contact's page with the look the design gives them, checked on one test contact holding each.
- **SC-002**: Every value reads the same as on the web page of the same contact, in English and in
  French.
- **SC-003**: From a phone, email, web address or address field, the matching iPhone app is reached in
  one tap.
- **SC-004**: A template page opened once online shows the same rendering offline after a relaunch.
- **SC-005**: The Accessibility Inspector audit reports no issue on a page holding every type, and
  every field can be read and every link used with VoiceOver at the largest text size.

## Assumptions

- Only the iOS frame of the design is followed; the header, pill tabs, Overview and Relationships tabs
  stay as spec 009 built them.
- The design's sample data (Chandler Bing) is illustrative; everything comes from the instance.
- The avatar field is the contact's picture, already shown in the header (spec 009); on a template
  page it shows as a small picture with its label, nothing more.
- A repeater row's title is its first filled sub-field, as the design's sample suggests; the web has
  no title for a row, so this is the app's choice.
- Reminders shown by the bell are read only; setting or changing one is a later feature.
- Fields are read, never edited, in this feature.
- The API this feature needs is in Monica since monicahq/monica#8129, except the words of a phone,
  email or address's own label and the value without it, added to Monica first (plan, research R2);
  until then those rows show the field's label and the instance's text. A related contact shows its initials on its colour (no picture), a related record a
  generic record icon with its kind's name, and an image's thumbnail is the full image scaled down.
