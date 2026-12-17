<!--
SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>

SPDX-License-Identifier: MPL-2.0
-->

# Architecture

We follow Apple's documented patterns for SwiftUI, Observation and Swift concurrency, and keep them
as simple as possible. This page shows what that means concretely in this repo.

## Layers

```
UI layer        SwiftUI screen views  ←  view model (@Observable, one `state`)
                         │ events            ▲ state
                         ▼                   │
Data layer                   Repository  →  data sources (URLSession, SwiftData, Keychain)
```

- Data flows **down** as state, events flow **up** as method calls (Unidirectional Data Flow).
- A **domain layer** (use cases) is only added when the same logic is needed by several view models.

## Folder layout

Organise by feature, not by technical type. XcodeGen picks up every file under `Monica/`:

```
Monica/
├── MonicaApp.swift           # @main entry point
├── Theme/                    # colours, fonts, button styles
├── Contacts/                 # one folder per feature
│   ├── ContactsScreen.swift  # stateful entry + stateless screen
│   ├── ContactsViewModel.swift
│   └── ContactsUiState.swift
├── Data/
│   └── Contacts/
│       ├── ContactsRepository.swift
│       └── ...data sources
└── Resources/                # Assets.xcassets, Localizable.xcstrings
```

## A screen, the reference way

```swift
// UI state: one immutable type describing everything the screen shows.
enum ContactsUiState: Equatable {
    case loading
    case success([Contact])
    case error
}

@MainActor @Observable
final class ContactsViewModel {
    private(set) var state: ContactsUiState = .loading
    private let repository: ContactsRepository

    init(repository: ContactsRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            state = .success(try await repository.contacts())
        } catch {
            state = .error
        }
    }
}

// Stateful entry point: owns the view model. No logic: the view model's tests cover it.
struct ContactsRoute: View {
    @State var viewModel: ContactsViewModel
    let onContactTap: (Contact.ID) -> Void

    var body: some View {
        ContactsScreen(state: viewModel.state, onContactTap: onContactTap)
            .task { await viewModel.load() }
    }
}

// Stateless screen: pure function of its inputs. This is what previews target.
struct ContactsScreen: View {
    let state: ContactsUiState
    let onContactTap: (Contact.ID) -> Void

    var body: some View { /* ... */ }
}
```

## Rules of thumb

- No business logic in views; no UIKit or SwiftUI types in view models.
- Repositories expose `async` functions for one-shot actions and `AsyncSequence` for observable data.
- Pass dependencies through initializers; never reach for a singleton (`URLSession.shared`, a
  global store) inside a type.
- All user-visible text in `Resources/Localizable.xcstrings`; give meaningful elements
  accessibility labels.
- A screen with no state yet is only the stateless screen view, shown by `MonicaApp`; the `Route`
  and view model arrive with the first state to hold (as `WelcomeRoute` did with the instance
  sheet).
- Small preferences (the instance address) live in `UserDefaults`, injected into the repository
  that owns them (`InstanceRepository`), never read through `UserDefaults.standard` in a type.
- Instance data kept on the phone goes in the offline copy's SwiftData store, never in
  `UserDefaults`, files or the Keychain.
- Use an Apple framework (SwiftData, BackgroundTasks, ...) or a Swift package only when a feature
  needs it, and justify a package in the feature's `plan.md`.

## Signing in and the session

People sign in on the instance's own web pages (OAuth 2.0 with PKCE), never in the app: see
`specs/002-login-registration`.

- `Auth/SessionManager` (`@MainActor @Observable`) is the only owner of the session. It starts and
  completes sign-in, renews access (one renewal at a time, every caller awaits it), signs out, and
  exposes `state` (signed in or out, and why). No other type reads a token: repositories call
  `authorized(method, path, json:)`, which renews and retries, and get the answer whatever its
  status (`authorizedGet` is the shortcut for callers that only expect success).
- `Auth/MonicaClient` talks to one instance. It is where tokens are kept at home: a bearer token
  goes only to the instance's own origin, redirects are never followed, the session has no
  cookies or cache. A client stops working once its session ends.
- `Instance/InstanceChecker` reads the instance's status and OAuth metadata before an address is
  saved and before each sign-in: every sign-in address comes from the instance.
- An instance behind a proxy that asks for a client certificate (mTLS): the person picks a `.p12`
  file in the instance sheet; `Instance/KeychainClientCertificates` opens it once, keeps the
  identity in the Keychain (this device only, never synced or backed up) and forgets the file and
  its passphrase. `MonicaClient` answers the TLS client-certificate challenge with it, for the
  instance's own origin only (`clientCertificateAnswer`); the check made before saving takes the
  candidate certificate, so a failed check changes nothing. A refusal is `AuthError.certificateRequired`,
  `.certificateRejected` or `.certificateUnavailable`: connection errors, never the end of a session.
  The certificate is erased when the instance changes or the person removes it, not at sign-out.
- Secrets (the session, a sign-in in progress, a logout to tell) live in the Keychain through
  `Auth/SecretStore`, readable on this device only. A fresh install wipes what an earlier install
  left there.
- `RootView` shows the welcome screen or the list of vaults from the session state, and receives the
  return address (`com.monicahq.ios:/oauth/callback`, declared in `Config/Info.plist`) when iOS
  opens the app with it.
- Release builds talk to instances over HTTPS only; Debug builds also accept `http` (see
  `Config/Info-Debug.plist`) for a Monica on the developer's machine.

## Calling the API

Each kind of data has one repository, its single source of truth (`Data/Vaults/VaultRepository`):
it builds the requests, decodes the answers, and turns statuses into `Data/ApiError`
(`failed(AuthError)`, `notFound` for a 404, `invalid(Refusal)` for a 422 with the instance's own
words, `failed(.unavailable)` for a 503: maintenance, or a service the instance needs, such as its
search engine, is down). View models call only repositories. What the API answers is kept in the offline copy
(below), and nowhere else on the phone. Repositories have no protocol: tests run them against the
fake Monica (see `docs/testing.md`).

## Offline copy

Every screen showing instance data stays readable offline (constitution, principle VIII). The full
rules are in `specs/004-offline-reading/contracts/offline-copy.md`; in short:

- `Data/Offline/OfflineCopy` is one SwiftData store (`Application Support/OfflineCopy/`), protected
  by Data Protection until the first unlock after a restart and excluded from backups. Its models
  are all in `Data/Offline/OfflineSchema.swift` (later versions in `OfflineSchemaV5.swift` to `OfflineSchemaV9.swift`), so erasing the folder erases every kind of data at
  once. The store has shipped: a change to a model adds a schema version (`OfflineSchemaV9` today,
  aliased `OfflineSchema`) and a stage to `OfflineMigrationPlan` (a lightweight one when it only adds
  optional properties), keeps the earlier versions unchanged, and is covered by a test opening a
  store written with the version before (`OfflineMigrationTests`).
- `SessionManager` owns its life: it opens the copy for the session (`Session.copyOwner`), erases
  it in `endLocally` before publishing `.signedOut` (every way a session ends goes through there),
  and sweeps it at launch (signed out, another owner, unreadable, 30 days without contact, clock
  moved back; never before the first unlock, when the Keychain cannot be read either). Repositories
  never open nor erase it.
- Repositories write only what the instance answered, right after a successful answer, and offer a
  `cachedX()` read returning `Cached<Value>` (the value and when it was answered).
  `Data/Dashboard/DashboardRepository` keeps each section of a vault's dashboard as one
  `CachedDashboardSection` row (its rows as JSON), replaced by each answer: the instance computes
  these lists, and the phone never edits them.
  `Data/Contacts/ContactRepository` keeps a vault's people as one `CachedContact` per contact, with
  its place in each filter's list (Everybody, Favourites, Partial); page 1 of a list replaces that
  list, a later page fills its own places, a contact left in no list is removed, and search answers
  are never kept (offline, the copy is searched on the phone).
  `Data/ContactPage/ContactPageRepository` loads a contact's page in six parts (the contact, its
  template pages, reminders, relationships, groups, life events), each asked on its own, and keeps
  each as one `CachedContactPart` (its value as JSON, `serverUpdatedAt` from the contact), replaced
  by each answer. A part the instance says is gone is forgotten with the rest of the contact
  (`forget(vaultID:contactID:)`); `ContactRepository.forget(vaultID:)` forgets a vault's pages too.
  The template pages are kept as the instance renders them: the phone never interprets a template.
  `Data/Search/SearchRepository` asks the vault search and keeps nothing: searches answered by the
  server are the constitution's named exception. When the instance cannot be reached, the Search
  screen reads the people People kept (`ContactRepository.keptPeople(vaultID:)`), says the results
  are partial and since when, and writes nothing.
- Every record carries five sync fields (`localID`, `serverID`, `syncState`, `serverUpdatedAt`,
  `syncedAt`) and every refresh goes through `reconcile`, which never touches a record with a
  change waiting: offline writing can come later without changing a record's identity.
- View models show the copy at once, then the instance's answer; when the instance cannot answer,
  they keep the copy and set `staleSince`, which screens show with `Offline/StaleNoticeView`.

```
Monica/Data/Offline/   OfflineCopy, OfflineSchema, SyncState, Reconcile, Cached
Monica/Offline/        StaleNotice (text), StaleNoticeView (the shared line), RelativeTime
```

## Photos

Photos are kept in the offline copy (`CachedPhoto`, schema version 9, `specs/025-offline-photos`):
the latest 200 faces and 30 field pictures, erased with the copy, so they show offline and after a
restart. `Data/Contacts/AvatarRepository` is their only source. It fetches a photo through
`SessionManager.authorizedImage(at:)`, which sends the token only to an address under the
signed-in instance's (and refuses any other before asking), keeps it in memory and in the copy, does
not ask again within an hour, keeps the old one when the instance cannot be reached and drops it on a
404. Addresses are derived from ids and `hasPhoto`, so rows of the copy keep none. A view model fills
its state's photos synchronously from `cached(at:)` when it shows rows, so no initials flash, then
asks for fresh ones with `.task(id:)`, apart from its load; the view decodes them, and draws
initials when there is none. The person's own photo goes through the same repository
(`ProfileRepository.photo(_:)`). `Contacts/FaceView` draws one face, photo or
initials, for every screen that shows people.

The images of a contact's template page follow the same path: `ContactUiState.imageAddresses` are
loaded with the faces and shown full screen by `ContactPage/ImageGalleryView`. A file of the page is
the one thing written to disk: `Data/ContactPage/ContactFileRepository` downloads it through
`SessionManager.authorizedFile(at:accept:)` into `OfflineCopy.downloads` (inside the protected,
never backed up copy folder, erased with it), the screen shows it with Quick Look, and closing the
preview deletes it.

## The signed-in app

`Vaults/VaultsRoute` is the signed-in home. It owns the `NavigationStack`, whose path holds `VaultsDestination`
values: a vault (`VaultDestination`), and above it its search (`SearchDestination`), and the new vault
sheet. The account button opens the settings menu (`Account/SettingsMenuView`), a panel from the leading
edge over the whole home, with the instance sheet and log out. `AccountUiState.page` picks what the home
shows: the vaults (their path kept) or a settings page such as `Profile/ProfileScreen`. The list hides the system navigation bar and draws its own
top bar, as the design does; pushed screens use the system bar and its Back button.

A vault opens in `Vaults/VaultRoute`, which holds the vault's tabs (`VaultTab`: the dashboard and
`People/PeopleScreen` today) under the shared `VaultTabBarView`, and keeps each tab's view model
alive while the other is shown. Both tabs draw the same floating `VaultTopBarView` (initials, vault
menu, a trailing button). Switching vault from the menu keeps the tab shown
(`VaultDestination.switching(to:on:)`). Buttons for features still to come are shown and disabled
(`VaultTopBarButton` without an action). The dashboard's search button pushes `Search/SearchScreen`,
which shows the system navigation bar, its back button and the system search bar.

A row of People or of Search pushes `ContactPage/ContactScreen` (`VaultsDestination.contact`,
`ContactDestination`). Its view model loads every part at once and each block shows its own
loading, failure (with Try again) or offline state, so one part failing never hides the others.
The tabs come from the contact's template (Overview, then one tab per template page, then
Relationships), and a page's sections and fields are drawn from what the instance answered, whatever
their type. Two pure functions decide how, without a view: `TemplateSection.blocks`
(`Data/ContactPage/SectionBlocks.swift`) cuts a section into titled cards, help texts and dividers,
and `TemplateField.display` (`FieldDisplay`, in `ContactPages+Derived.swift`) says how one field
is drawn: text, choices, a link, an address, a related record, a file, an image, rows, hidden or
not recorded. The field's type stays the instance's string, so an unknown type still shows its
value. `ContactPage/FieldView` and its row views only draw what `display` says. The contact page keeps the vault's tab bar: choosing a tab cuts the path back to the
vault (`[VaultsDestination].backToVault()`) and hands `VaultRoute` a `VaultTabRequest`, a tab and a
serial, so asking for the tab already shown still works.

## Languages

- Every text lives in `Monica/Resources/Localizable.xcstrings`, under a key shared with the
  Android app when the text exists there (`welcome_title`), with a value for English (source and
  fallback) and every translation. French is provided.
- iOS lists the languages of the catalog in the app's page of the Settings app, so people can
  choose the app's language without changing the device's.
- A text that includes a value uses one format string (`Instance: %@`), never concatenation, so
  each language can place the value where its grammar wants it.

## Theme

`Theme/` and the colour sets of `Assets.xcassets/Colors` hold the Monica design system
(shadcn-like greys, no accent colour, system font), in light and dark. Xcode generates a symbol for
each colour: use `Color.page`, `Color.ink`, `Color.muted`... and the `PrimaryButtonStyle` and
`OutlinedButtonStyle` in screens, never raw colours. Text uses the system text styles so it follows
Dynamic Type.

- Screens of the signed-in app sit on the grouped grey (`Color.groupedPage`) with cards in
  `Color.groupedCard`, and secondary text in `Color.groupedMuted`, which keeps 4.5:1 on that grey
  (`Color.muted` does not).
- Faces are ringed in `Color.faceOutline`, measured at 3:1 on the card in light and dark
  (`Color.hairlineStrong` is lighter: it is for separators, not for shapes that must be seen).
- A vault's colour is one of eight pairs (initial and tint, `Colors/Vault`), measured at 4.5:1 in
  light and dark; `Theme/VaultColours.swift` maps `VaultColour` to them and to a spoken name.
- Actions that open another app or a link (call, message, mail, a phone or web address in a
  field) use `Color.action`, the only blue of the app, measured at 4.5:1 on the card in light and
  dark.
- Controls floating over content use `Theme/FloatingStyles.swift`: Liquid Glass from iOS 26, the
  standard material or a solid fill before, and solid with Reduce Transparency.
