# Implementation Plan: Every field type on a contact's template pages

**Branch**: `2026-12-04-contact-pages` | **Date**: 2026-12-04 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/010-contact-page-fields/spec.md`

## Summary

Spec 009 draws every field of a template page the same way (label above the instance's text). This
feature gives each of Monica's 22 field types the look of the design's iOS frame, using the details
the pages answer gained in monicahq/monica#8129: layout elements (headings, dividers, help texts) in
their place, multiselect pills, address lines tappable to Maps, the reminder bell with its phrase,
relation rows that open a contact of the vault, file tiles opened in Quick Look, image thumbnails with
a full-screen gallery, and repeaters as boxes. Empty fields keep "Not recorded" (clarification).

The design stays data-driven: `type` remains a raw string; two pure functions decide everything
(`TemplateSection.blocks` for layout, `TemplateField.display` for a field), with a fallback to 009's
text for unknown types and older instances. Images reuse `AvatarRepository` (memory only); files are
downloaded by a new `ContactFileRepository` into the offline copy's folder, so the copy's protection
and single erasure cover them. One small Monica addition comes first: the words of a phone, email or
address's own label and the value without it (research R2, chosen by the user).

## Technical Context

**Language/Version**: Swift 6 language mode, Xcode (latest stable)

**Primary Dependencies**: SwiftUI (`Layout` for wrapping pills, `ViewThatFits`/`dynamicTypeSize`,
paging `TabView`, `fullScreenCover`, `openURL`), QuickLook (`quickLookPreview`), Observation,
Foundation (`ByteCountFormatStyle`, `URLComponents`); no new package

**Storage**: offline copy unchanged (`CachedContactPart`, JSON of the `pages` part, new optional keys,
no schema version, R9); downloaded files in `OfflineCopy.downloads` while previewed; images in memory

**Testing**: Swift Testing in `MonicaTests`, `FakeMonica` (pages answer with every type, file content
route), temporary copy folders; no UI tests

**Target Platform**: iOS 18+, iPhone

**Project Type**: mobile app (native iOS) consuming the Monica JSON API

**Performance Goals**: a page with every type draws from the copy within 1 s of choosing its tab;
thumbnails load after the text, never blocking it; no extra request to open a page (images and files
only when shown or tapped)

**Constraints**: no value formatted or parsed by the app (FR-002, FR-012); nothing written to the
instance; WCAG 2.2 AA; English and French; no `!`; files never kept beyond the preview, images never on
disk

**Scale/Scope**: 22 field types, one repository, ~10 view files touched or added, about 25 strings,
one Monica pull request (two keys)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | How the plan meets it |
|---|---|
| Product context | Only public endpoints, #8129 for details and file content; the missing label words are added to Monica first (R2), with 009's text as fallback until then; web wording ("Not recorded") and behaviour (empty fields shown) kept |
| I. Simplicity | No package, target or protocol. Raw `type` + two pure functions instead of a type hierarchy; images reuse `AvatarRepository` and `state.avatars`; files reuse the copy's folder; no schema change |
| II. Apple practices | `@Observable @MainActor` view model, one `state`; stateless views switching on `FieldDisplay`; Quick Look, `openURL`, `fullScreenCover`, system text styles and SF Symbols; `SessionManager` and `OfflineCopy` injected; no `!` |
| III. Unit tested | Decoding (new keys, hidden, older JSON), `blocks`, `display` for each type and fallback, labels, row titles, images, file kinds and sizes, links (tel, mailto, https without scheme, Maps), the repository (download, 404, refused address, no copy, remove), `authorizedFile`, `downloads` erased, every new view model event and state |
| IV. No UI tests | Each display and overlay state is a `FieldDisplay` or `ContactUiState` value asserted in tests; previews of every type, empty page, hidden, fallback, gallery, failed file, light/dark/French/accessibility size; checked by hand ([quickstart.md](quickstart.md)) |
| V. Native | SwiftUI, QuickLook, Foundation |
| VI. Multilingual | New keys in English and French, web wording reused (R10); sizes and labels lower-cased with the person's locale; instance values shown as received |
| VII. Accessible | Headings, one element per row, links with traits and hints, the bell spoken, pills read as a list, relation/file/image buttons only when they act, gallery closable by button and escape, 44 pt targets, one-column grids at accessibility sizes, contrast measured; reviewer agent, Inspector, VoiceOver |
| VIII. Offline | The page shows its copy at once and says it is not up to date (009); older copies decode; files only in the copy's protected, non-backed-up folder, erased with it at every session end and removed after preview; images in memory, forgotten with the session; offline, an image or file never fetched says "Not available offline" |

**Result**: PASS. Re-checked after Phase 1 design: PASS. One point recorded in Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/010-contact-page-fields/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── monica-api.md
│   └── ui.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
../monica (first, own pull request)
├── app/Http/Resources/ContactPagesResource.php      # value_label, unlabelled_value (R2)
├── resources/docs/api/06-contacts.php, api-changelog/<date>.php
└── tests/Feature/Controllers/Api/ContactPagesControllerTest.php

Monica/
├── MonicaApp.swift                                  # builds ContactFileRepository
├── RootView.swift                                   # passes it to makeContact
├── Auth/SessionManager.swift                        # authorizedFile(at:); authorizedImage calls it
├── Data/
│   ├── Offline/OfflineCopy.swift                    # downloads folder
│   └── ContactPage/
│       ├── ContactPage.swift                        # TemplateField details, RelatedRecord, TemplateFile
│       ├── ContactPageResource.swift                # pages answer
│       ├── TemplateFieldResource.swift              # NEW (moved out): decoding of the field keys
│       ├── ContactPages+Derived.swift               # display, rowLabel, isFilled, count, webLink
│       ├── SectionBlocks.swift                      # NEW: SectionBlock, TemplateSection.blocks, FieldRow title, page images
│       ├── FileKind.swift                           # NEW: extension, kind from mime type
│       └── ContactFileRepository.swift              # NEW
├── Auth/TokenResponse.swift                         # NEW (moved out of SessionManager.swift, file length)
├── Debug/FakeMonica+ContactPage.swift               # field helpers; file content route
├── Debug/FakeMonica+ContactSheets.swift             # NEW: pages with every type (the design's sample)
├── ContactPage/
│   ├── TemplatePageView.swift                       # blocks, cards, help, divider, empty page
│   ├── FieldView.swift                              # NEW (moved out): switch on display, simple rows, links, pills, FlowLayout
│   ├── RelationRowView.swift                        # NEW: related contact or record
│   ├── FileRowView.swift                            # NEW: file tile
│   ├── ImagesRowView.swift                          # NEW: row of up to three thumbnails
│   ├── RepeaterView.swift                           # NEW: repeater boxes
│   ├── ImageGalleryView.swift                       # NEW: full-screen images
│   ├── ContactScreen.swift                          # gallery cover, Quick Look, file notice
│   ├── ContactScreen+Previews.swift                 # every-type page, gallery, failed file
│   ├── ContactUiState.swift                         # gallery, preview, imageAddresses
│   └── ContactViewModel.swift                       # openImage, showImage, closeGallery, openFile, closePreview
└── Resources/Localizable.xcstrings                  # new keys, en + fr

MonicaTests/
├── Data/ContactPage/ContactPageDecodingTests.swift  # new keys, hidden, older JSON
├── Data/ContactPage/ContactPagesTests.swift         # display, labels, links, counts
├── Data/ContactPage/SectionBlocksTests.swift        # NEW
├── Data/ContactPage/FileKindTests.swift             # NEW
├── Data/ContactPage/ContactFileRepositoryTests.swift # NEW
├── Auth/SessionManagerImageTests.swift              # authorizedFile
├── Data/Offline/OfflineCopyTests.swift              # downloads inside the folder, erased
├── ContactPage/ContactUiStateTests.swift
├── ContactPage/ContactViewModelTests.swift          # pages, thumbnails
└── ContactPage/ContactViewModelFilesTests.swift     # NEW: gallery, preview

specs/004-offline-reading/contracts/offline-copy.md  # OfflineCopy.downloads
docs/architecture.md, docs/FEATURES.md               # ContactFileRepository, field types
```

**Structure Decision**: the single app target and its feature folders, as 009. Field logic stays in
`Data/ContactPage` (pure, tested); views in `ContactPage/`, split so no file grows past SwiftLint's
limits.

## Complexity Tracking

| Point | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| Story 2's labels depend on a second Monica pull request (R2), so the feature lands with a fallback for phones, emails and addresses until that change is merged and deployed | The pages answer gives a label id, not its words, and writes the label into `value`; the design needs them apart | Parsing `value` breaks FR-012 and every translation; `/value-lists` costs a request and shows ungrouped numbers (rejected by the user) |
