# Contract: photos in the offline copy

Amends `specs/004-offline-reading/contracts/offline-copy.md` (which said photos stay in memory).

```text
AvatarRepository (@MainActor final class), Monica/Data/Contacts/AvatarRepository.swift
init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init)
enum PhotoKind { case face, picture }
func avatar(at: URL, kind: PhotoKind = .face) async -> Data?   // memory → copy (< 1 h) → instance
func cached(at: URL) -> Data?                                   // memory → copy, any age; synchronous
func forget(_ addresses: [URL])                                 // own photo replaced
```

What a feature does: ask `cached(at:)` when it builds its state, `avatar(at:kind:)` to refresh, and
draw initials on nil. What it never does: write a photo anywhere else, keep an address a user can
read off the phone outside the copy, or erase a photo itself.

Tests: copy shown offline and after restart (new repository on the same copy), fresh photo not
fetched again, stale photo kept when the instance is unreachable, 404 dropped, caps per kind, other
session never sees the photos, rows gone after a session end, V8 store opens with V9.
