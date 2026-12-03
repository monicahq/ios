# Data Model: A contact's page

App types only; the API's shapes are in [contracts/monica-api.md](contracts/monica-api.md). Every type
is a value type, `Hashable`, `Codable` (kept in the copy as JSON) and `Sendable`, unless said.

## Parts (`Data/ContactPage/ContactPage.swift`)

```text
enum ContactPart: String, CaseIterable, Codable   contact | pages | reminders | relationships | groups | timeline
```

### ContactSummary (part `contact`)

| Field | Type | From |
|---|---|---|
| id | String | `id` |
| name | String | `attributes.name` |
| initials, colour | String?, String? | `initials`, `avatar_colour` (face, as People) |
| hasPhoto | Bool | `avatar != nil` |
| isFavourite, isPartial, isArchived, isMe | Bool | the same flags, false when absent |
| age | Int? | `age` |
| templateName | String | `template_name` |
| lastInTouch | Date? | `last_interaction_at` (seconds) |
| updatedAt | Date? | `updated_at`, the record's `serverUpdatedAt` |

Derived (pure, unit tested): `subtitle` = age phrase and template name joined by " · ", the age
phrase alone, or the template name alone (spec, Story 1).

### ContactPages (part `pages`)

```text
ContactPages
└── pages: [TemplatePage]            id, key, label, sections
    └── sections: [TemplateSection]  id, title, fields
        └── fields: [TemplateField]
              id, label, type (raw String), isHidden,
              value: String?, rawValue: String? (input.value, phone and email only),
              fileName: String?, rows: [FieldRow]?
              └── FieldRow: id (String), fields: [TemplateField]
```

Derived (pure, `ContactPagesText.swift` or on the types, unit tested):

- `TemplateField.isFilled`: a value, a file name, or at least one row.
- `TemplateField.shown`: `.hidden` when `isHidden`; `.notRecorded` when not filled; `.text(value)`;
  `.file(name)`; `.rows`.
- `TemplatePage.count`: filled fields of its sections; nil when 0.
- `TemplateField.link`: the URL a phone, email or http(s) url field opens, from `rawValue` (R5).
- `ContactPages.reachableBy`: `Reach(phone: String?, email: String?)`, the first non-hidden phone and
  email in order, rows included (R5).

### ContactReminders (part `reminders`)

| Field | Type | Notes |
|---|---|---|
| dates | [ReminderDate] | waiting dates only (R2), the instance's order |

`ReminderDate`: `id`, `name`, `day: Day`, `category: overdue | today | upcoming`, `repeat: Repeat?`
(`cadence: once | weekly | monthly | yearly`, `interval: Int`). Derived: `awaitingCount` (overdue +
today), `dates(in: ReminderFilter)`, and the repeat phrase (pure, `ContactPageText`).

`ReminderFilter`: `all | overdue | today | upcoming`.

### ContactRelationships (part `relationships`)

`relationships: [Relation]`, each with `id`, `typeName`, `behaviour: parentage | romantic | none`,
`status: current | ended`, `other: Related` (the side that is not the contact: `id`, `name`,
`isPartial`, `role`), `contactHoldsRoleA: Bool`.

Derived (pure, unit tested): `immediateFamily: ImmediateFamily` (`parents`, `children`, `partners`,
each `[Related]`, R4); `byType: [(typeName, [Relation])]`, current first; `total`.

The type's behaviour is joined from `/relationship-types` when the part is fetched; only the joined
result is kept.

### ContactGroups (part `groups`)

`memberships: [Membership]`: `id`, `groupName`, `joinedOn: Day?`, `leftOn: Day?`, `isCurrent`.
Derived: the dates phrase ("Since …", "… to …", "Until …").

### ContactTimeline (part `timeline`)

`events: [TimelineEvent]` (`id`, `title`, `day: Day?`, `precision: DatePrecision`, `place: String?`,
`note: String?`, `others: [String]`: participants other than the contact), `total: Int`. Derived:
`byYear` (newest first, with each year's count) and `hasMore` (`total > events.count`).

## Screen state (`ContactPage/ContactUiState.swift`)

```text
ContactUiState
├── contact: PartState<ContactSummary>
├── parts: [ContactPart: PartState<…>]   one per other part (typed accessors below)
├── tab: ContactTab = .overview          .overview | .page(id) | .relationships
├── reminderFilter: ReminderFilter = .all
├── photoBase: String?, avatars: [URL: Data]
└── notice: ContactNotice?               one-time (no app for an action)
```

`PartState<Value>` (generic, replacing nothing existing: the dashboard keeps its own
`SectionState`):

```text
loading
loaded(Value, staleSince: Date?)   the instance's answer (nil), or the copy since that date
failed(AuthError)                  nothing to show, Try again
notFound                            contact only
unavailable                         groups only (switched off)
```

Derived (pure, unit tested):

- `tabs: [TabItem]`: Overview, each page with its count, Relationships with its total (count nil when
  zero or not loaded); `selectedTab` falls back to Overview when its page is gone.
- `staleSince`: the oldest `staleSince` of the parts shown.
- `facts: [Fact]`: Last in touch (relative or "never"), Reminders (awaiting count or "none waiting",
  only once `reminders` is loaded), Template.
- `quickActions: [QuickAction]`: call and message when a phone, mail when an email, then event
  (always, inactive).
- `face`: with a photo address only when `contact` is the instance's answer.

## Offline record (`Data/Offline/OfflineSchema.swift`, `OfflineSchemaV5`)

```text
@Model CachedContactPart
  localID: UUID (unique)       serverID: String? (nil)     syncState: SyncState (.synced)
  serverUpdatedAt: Date?       syncedAt: Date              (the five sync fields)
  vaultID: String              contactID: String           part: String (ContactPart raw value)
  content: Data                (the part's value as JSON)
```

- One record per (vault, contact, part); replaced by each answer of that part.
- `serverUpdatedAt` is the contact's `updated_at` for the `contact` part, nil for the others (the
  instance gives no date for computed lists).
- Removed: the contact's records on a 404 of `contact`; a vault's records with
  `ContactRepository.forget(vaultID:)`; everything at session end and after 30 days (the store).
- A record whose `content` cannot be decoded (written by a later app version) reads as absent.
- Read only on the phone: `syncState` stays `.synced`; `reconcile` is not needed for a part, which is
  replaced whole, as a dashboard section.

## State transitions (per part)

```text
open ─▶ copy? ──yes─▶ loaded(copy, staleSince: shown stale or nil) ─┐
          └─no──▶ loading ───────────────────────────────────────────┤
                                                                    ▼
                                        instance answers ─▶ loaded(answer, nil), copy replaced
                                        network / 5xx / 429 ─▶ loaded(copy, staleSince: copy date) or failed
                                        404 on contact ─▶ notFound (page), parts forgotten
                                        404 on groups ─▶ unavailable
                                        session ended ─▶ unchanged (the app goes to welcome)
```
