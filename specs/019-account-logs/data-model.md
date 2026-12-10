# Data Model: Account Logs

All types are `Sendable`, and every type kept in the copy is `Codable` and `Equatable`. They live in
`Monica/Data/Logs/` unless said otherwise.

## LogEntry

One entry of `GET /logs`. It is read only.

| Field | Type | From | Notes |
|---|---|---|---|
| `id` | `String` | `id` | Identifies the entry; repeated ids are dropped when a page is appended (research R4) |
| `author` | `String` | `attributes.author` | A name, an address, or "The system", already written by the instance |
| `action` | `String` | `attributes.action` | A key such as `vault_created`; any value is accepted |
| `description` | `String` | `attributes.description` | The sentence, in the request's language |
| `ipAddress` | `String?` | `attributes.ip_address` | Nil for the system |
| `createdAt` | `Date` | `attributes.created_at` | Seconds since 1970 |

`parameters` and `source` are not decoded (spec: not shown). A row that cannot be decoded is dropped
by `ApiPage`, as everywhere.

## EmailSent

One email from `GET /emails-sent` or `GET /emails-sent/{id}`.

| Field | Type | From | Notes |
|---|---|---|---|
| `id` | `String` | `id` | |
| `subject` | `String?` | `attributes.subject` | Nil on an old record: shown as "No subject" |
| `emailAddress` | `String` | `attributes.email_address` | |
| `status` | `EmailDeliveryStatus` | `attributes.delivery_status` | |
| `sentAt` | `Date?` | `attributes.sent_at` | Nil: no "Sent :time" |
| `body` | `String?` | `attributes.body` | Only from `GET /emails-sent/{id}`; HTML with its links removed by the instance |

`email_type`, `delivered_at`, `bounced_at`, `complained_at` and `created_at` are not decoded, because
the instance has already summed them up as `delivery_status`.

## EmailDeliveryStatus

`enum EmailDeliveryStatus: String, Codable { case delivered, sent, bounced, complained }`. A value it
does not know decodes as `.sent` ("On its way"), the neutral reading: the instance has not confirmed
it. Each case gives its title (the web's word), its SF Symbol and its tone (success, warning, danger,
danger).

## AccountLogPage / EmailsPage (kept parts)

```text
struct KeptActivity: Codable, Equatable { entries: [LogEntry]; total: Int }
struct KeptEmails:   Codable, Equatable { emails: [EmailSent]; total: Int }
```

These are the contents of the `activity` and `emails` parts. `total` tells whether more exist
(Activity: more pages; emails: Browse all emails when `total > 5`).

## CachedAccountPart (offline copy, schema V7)

`Monica/Data/Offline/OfflineSchemaV7.swift`, a lightweight stage from V6.

| Field | Type | Notes |
|---|---|---|
| `localID` | `UUID`, unique | Sync field |
| `serverID` | `String?` | Sync field; the email's id for `email:<id>`, nil otherwise |
| `syncState` | `SyncState` | Sync field; always `.synced` (read only) |
| `serverUpdatedAt` | `Date?` | Sync field; nil (the instance gives no modification time for these lists) |
| `syncedAt` | `Date` | When the instance answered: the "Last updated" of the notice |
| `part` | `String`, unique | `activity`, `emails`, or `email:<id>` |
| `content` | `Data` | JSON of `KeptActivity`, `KeptEmails` or `EmailSent` |
| `readAt` | `Date` | Last time an `email:<id>` was shown; it chooses which copy goes past 20 (research R3) |

The whole store is erased by `OfflineCopy.erase()` at every session end and after 30 days. Nothing is
added for this.

## PagedList<Item: Identifiable & Equatable>

A pure value type (`Monica/Data/Logs/PagedList.swift`) shared by Activity and the full email list
(research R9).

| Field | Meaning |
|---|---|
| `items: [Item]` | Shown, in order, without repeated ids |
| `pagesLoaded: Int` | 0 before the first answer |
| `total: Int` | The instance's last `meta.total` |
| `isComplete: Bool` | The last page was short, or `items.count >= total` |

The operations are `replacingFirst(page:total:pageSize:)` (load or refresh),
`appending(page:total:pageSize:)` (more), and `nextPage` (nil when complete).

## UI states

### LogsUiState

```text
activity: Load<PagedList<LogEntry>>     // loading | failed(message) | ready(list)
footer: Footer                           // idle | loading | failed(message) | offline | end
emails: Load<KeptEmails>                 // same Load as activity
stale: StaleNotice?                      // "Not up to date. Last updated…" when showing the copy
isRefreshing: Bool
now: Date                                // for the relative times
```

These derived values are tested: `showsBrowseAllEmails` is true when `total > 5`. The empty states
show when an answer has no rows. `rowLabel(for:)` gives each row's VoiceOver text.

### EmailsUiState

`list: Load<PagedList<EmailSent>>`, `footer: Footer`, `stale: StaleNotice?`, `now: Date`.

### EmailUiState

`email: EmailSent` (the row it was opened from, shown at once), `copy: CopyState` (`loading`,
`ready(text)`, `notKept`, `failed(message)`), `stale: StaleNotice?`. The text is
`EmailText.plain(fromHTML:)` of the body.

## Transitions (LogsViewModel)

```text
appear ─► copy kept? ─yes─► ready(copy) + stale ─► fetch page 1 ─ok─► ready(answer), stale nil
                     └no──► loading ─────────────► fetch page 1 ─ok─► ready(answer)
                                                                 └fail─► copy? keep + stale : failed
footer appears ─► nextPage? ─► footer loading ─ok─► append, footer idle/end
                                               └offline─► footer offline (Try again)
                                               └fail─► footer failed(message) (Try again)
pull to refresh ─► fetch page 1 and recent emails again; the list is replaced, never appended
```
