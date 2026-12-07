# Data Model: Open a Contact From the Vault Dashboard

No new stored data, no change to the offline copy.

- **PersonEntry** (existing, `Monica/Data/Dashboard/Dashboard.swift`): `id` is the contact's id, used
  as `ContactDestination.contactID`; the vault is the dashboard's.
- **DashboardSectionKind.opensContacts** (new, computed): `true` for `.favourites` and `.recent`,
  `false` for `.timeline` and `.attention`.
- **[VaultsDestination].opening(_:)** (new, pure): the path after opening a contact: the contact
  appended; unchanged when that same contact is already on top.

State transitions of a section when the dashboard shows again after a contact's page: `.loaded(copy,
staleSince: nil)` → `.loaded(answer, staleSince: nil)` online; offline it stays `.loaded(copy,
staleSince: date)`. It never goes back to `.loading` when a copy exists.
