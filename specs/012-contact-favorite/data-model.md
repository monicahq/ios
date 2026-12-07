# Data Model: Mark a contact as a favourite from their page

No new stored entity and no schema change. The contact's existing `isFavourite` becomes changeable.

## ContactSummary (existing, `Monica/Data/ContactPage/ContactPage.swift`)

- `isFavourite: Bool`: unchanged. After a confirmed change, the whole summary is replaced by the
  instance's answer (`ContactSummaryResource.summary`), not patched on the phone.

## CachedContactPart (existing, offline copy)

- The row for part `contact` of `(vaultID, contactID)` is rewritten with the PUT answer: `content`,
  `serverUpdatedAt` (`updated_at`), `syncedAt` (now). Same code path as a GET (`keep`).
- Never written before the instance answers, so no row ever holds a change waiting.
- Erased by `SessionManager` with the rest of the copy, as today.

## FavouriteChange (new, `Monica/ContactPage/ContactUiState.swift`)

The state of a change asked from the star. `ContactUiState.favourite: FavouriteChange?`, nil when no
change was asked or its message was dismissed.

| Case | Meaning | Star | Shown |
| --- | --- | --- | --- |
| `nil` | nothing asked | state of `contact` | nothing |
| `.saving(wanted: Bool)` | request under way | state of `contact`, progress, inactive | nothing |
| `.done(isFavourite: Bool)` | the instance confirmed | answered state | nothing visible; VoiceOver hears "Marked as a favourite." / "No longer a favourite." |
| `.failed(FavouriteFailure)` | the change was not made | state of `contact` | message card with Dismiss, announced |

`FavouriteFailure`: `.offline` (unreachable, timeout) | `.other(AuthError)`.

### State transitions (`ContactViewModel`)

```text
toggleFavourite()
  guard contact loaded (fresh or copy), favourite is not .saving   → else no-op
  favourite = .saving(wanted: !summary.isFavourite)
  setFavourite(wanted)
    success(summary)        → contact = .loaded(summary, staleSince: nil); favourite = .done(summary.isFavourite)
    .notFound               → contact = .notFound; forget copy; favourite = nil
    session ended/expired   → favourite = nil (welcome screen follows)
    cancelled               → favourite = nil
    unreachable / timeout   → favourite = .failed(.offline)
    other / invalid         → favourite = .failed(.other(error))

dismissFavouriteMessage()   → favourite = nil
load() answer               → favourite untouched (a refresh never hides a message being read)
```

Note: on success the contact part becomes fresh (`staleSince: nil`); the other parts keep their own
state, so the page may still say "Not up to date" for them.
