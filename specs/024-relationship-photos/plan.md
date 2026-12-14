# Implementation Plan: Photos of related people in the relationships of a contact

**Branch**: `2026-12-14-relationship-photos` | **Date**: 2026-12-14 | **Spec**: [spec.md](spec.md)

## Summary

The relationships answer now carries `avatar` for each person (monicahq/monica#8262). The app reads
its presence into `Related.hasPhoto`, derives the photo address like every other contact photo
(`PersonEntry.face`), loads it with the existing `AvatarRepository` through `ContactViewModel.loadAvatars`,
and `RelatedRowView` draws it with `FaceView`. Nothing new is stored: only presence is kept in the
copy, never an address nor bytes. Mirrors Android `specs/029-relationship-photos`.

## Technical Context

**Language/Version**: Swift 6, SwiftUI, iOS 18. **Dependencies**: none new. **Storage**: none added
(`Related` gains one boolean in the existing offline copy). **Testing**: Swift Testing in `MonicaTests`
with the fake instance; no UI tests. **Constraints**: no photo in the copy, VoiceOver unchanged.

## Constitution Check

Simple (reuses `FaceView`, `AvatarRepository`, `PersonEntry.face`): pass. Official practices (state in
`ContactUiState`, stateless views): pass. Unit tested: decoding, state and view model tests. No UI
tests: pass. Native: pass. Multilingual: no new text. Accessible: `FaceView` is already hidden from
VoiceOver, rows keep their combined label. Offline: only presence kept, address derived only from a
fresh answer.

## Source Code

```text
Monica/Data/ContactPage/ContactPage.swift          # Related.hasPhoto, tolerant decoding of older copies
Monica/Data/ContactPage/ContactPageResource.swift  # RelationshipSide.avatar -> Related.hasPhoto
Monica/ContactPage/ContactUiState.swift            # face(of:), relatedAddresses
Monica/ContactPage/ContactViewModel.swift          # loadAvatars also loads the people linked
Monica/ContactPage/ContactScreen.swift             # task id, RelationshipsView arguments
Monica/ContactPage/RelationshipsView.swift, ContactOverviewView.swift, ContactRowViews.swift
Monica/Debug/FakeMonica+ContactPage.swift, FakeMonica+ContactSheets.swift   # fake sends avatar
MonicaTests/...                                    # decoding, ContactUiState, ContactViewModel
docs/FEATURES.md
```
