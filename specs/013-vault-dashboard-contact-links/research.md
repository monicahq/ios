# Research: Open a Contact From the Vault Dashboard

No open question was left in the Technical Context; these are the decisions made while reading the
code of `specs/006-vault-dashboard` and `specs/009-contact-view`.

## R1. How a dashboard row opens a contact

- **Decision**: `DashboardSectionView` wraps each person row of Favourite people and Recently viewed in
  a `Button` that calls a new `onOpen(contactID)` closure. `DashboardScreen` and `DashboardRoute` pass it
  up to `VaultRoute`, whose existing `onOpenContact` already pushes `.contact(ContactDestination)` on
  the vaults' navigation stack (`VaultsScreen.open(contact:in:)`), as People does.
- **Rationale**: the contact's page, its offline copy, its back button and its tab bar already work
  from People and search (FR-003). Using the same path gives the same page for free.
- **Alternatives considered**: a `NavigationLink(value:)` in the row: rejected, the screen view would
  then know the navigation type, and People already uses a closure. An `open` event on the view model:
  rejected, the view model would only forward the id (People does not have one either).

## R2. Which rows open a contact

- **Decision**: a property `DashboardSectionKind.opensContacts` (true for `.favourites` and `.recent`)
  decides whether a person row is a button. Timeline and Needs your attention keep inert rows (FR-008).
- **Rationale**: the constitution keeps "what a tap does" out of the screen view, in a unit-tested pure
  function. The "All favourites" link keeps its disabled button.

## R3. Recently viewed after coming back (FR-005)

- **Decision**: no new code. `DashboardRoute` loads in `.task`, which SwiftUI cancels when a contact is
  pushed above the vault and runs again when the vault shows again. `loadSection` first puts back the
  section's copy (no spinner, no flicker, photos kept since `staleSince` stays nil) and then the
  instance's answer.
- **Server**: `GET /api/v1/vaults/{vault}/contacts/{contact}` dispatches `RecordContactVisit` on the
  `low` queue (`app/Http/Controllers/Api/ContactController.php`), which sets `last_consulted_at`, the
  field `sort=last-viewed` orders by. With a synchronous queue the new order is there on return; with a
  worker it lands seconds later, at the next load. The app does not reorder the list itself.
- **Alternatives considered**: moving the opened contact first in the state: rejected, the app must not
  compute what the instance answers (006 FR-009), and it would be wrong offline and when the visit is
  not recorded.
- **Test**: a view model test chains load, a changed Recently viewed answer, load again, and checks the
  section never goes back to loading and ends with the new order.

## R4. A row tapped twice

- **Decision**: `[VaultsDestination].opening(_ contact: ContactDestination)` returns the path with the
  contact appended, unchanged when that contact is already on top. `VaultsScreen.open(contact:in:)`
  uses it, so People, search and contact links get the same guard.
- **Rationale**: a second tap during the push animation otherwise stacks the same page twice (spec
  edge case). Pure, tested in `VaultDestinationTests`.

## R5. How the row shows it can be tapped (FR-006, FR-007)

- **Decision**: the row keeps its look and gains a trailing `chevron.right` (as the "All favourites"
  link of the same card), hidden from VoiceOver, and `.buttonStyle(.plain)` with a full-width content
  shape. VoiceOver reads one element: the name, the "when" for Recently viewed, and the Button trait.
  The rows are already at least 60 pt tall.
- **Rationale**: inside a card whose link already draws a chevron, a row that leads further draws one
  too; it says so by shape, not colour. `specs/006-vault-dashboard/contracts/ui.md` said rows drew no
  chevron only because they had no target yet.
- **Strings**: none added; the Button trait is spoken by iOS in every language.
