# UI Contract: Settings menu, Profile, Delete your account

Built with the app's components (`Theme/`: `groupedPage`, `groupedCard`, `ink`, `groupedMuted`,
`hairline`, button styles, form styles), matching the design canvas's iOS row. Every text in the String
Catalog (en, fr); web wording first.

## Settings menu (`Monica/Account/SettingsMenuView.swift`)

```text
┌──────────────────────────────┬───────┐
│ [RF]  (48 pt photo/initials)  │ dimmed│ ← "Close the menu" button (whole area)
│ Regis Freyd          (17 semi)│ screen│
│ rfreyd@fastmail.fm  (13 muted)│ behind│
│──────────────────────────────│       │
│ ‹ Back to your vaults         │       │ ← only when a settings page shows
│ YOU                  (header) │       │
│ ▣ Profile      (selected bg)  │       │ ← .isSelected when page == .profile
│ ▢ Security and access (muted) │       │ ← disabled, value "Not available yet."
│ …                             │       │
│ CONTACTS AND TYPES / POSSESSIONS / ACCOUNT
│──────────────────────────────│       │
│ ⛁ Connected to app.monicahq…  │       │ ← opens the instance sheet (as today)
│ [ Log out ]                   │       │ ← confirmation alert (as today)
└──────────────────────────────┴───────┘
```

- Width min(310, screen − 80); scrolls; rows ≥ 44 pt; group titles uppercase caption, `.isHeader`.
- Opens: slide from leading (fade with Reduce Motion); focus on the name. Closes: dimmed area, drag to
  leading, escape gesture; focus back on the account button.
- Icons (SF Symbols): Profile `person.crop.circle`, Security and access `lock`, Preferences `gearshape`,
  Notifications `bell`, Logs `clock.arrow.circlepath`, Export and import `arrow.up.arrow.down`, Contacts
  and more `building.2`, Keep in touch `arrow.triangle.2.circlepath`, Templates `square.stack`, Value
  lists `list.bullet`, Relationship types `person.2`, Life event types `waveform.path.ecg`, Locations
  `mappin.and.ellipse`, Possession types `tag`, Possession tags `number`, Possession conditions `star`,
  Billing `creditcard`. Decorative (`accessibilityHidden`).

## Account button (`VaultTopBarView`, `VaultsScreen`, Profile's bar)

Shows the 96 px photo in the 36 pt circle when there is one, else initials, else the person symbol.
Label "Your account", value the name, hint "Opens the settings menu."

## Profile (`Monica/Profile/ProfileScreen.swift`)

```text
(RF)        Profile                  ← account button leading; inline title
[ Not up to date. Last updated … ]   ← StaleNoticeView when staleSince
        ( 96 pt photo / initials )
          [ Choose a photo ]          ← PhotosPicker; hidden when uploads unavailable
          [ Remove the photo ]        ← text button, when hasPhoto → "Remove it for good?"
  A square photo reads best. …        ← or "Uploads are unavailable on this account for now."
  <photo error>
DETAILS
  First name [Regis        ]  <error>
  Last name  [Freyd        ]  <error>
  [ Save changes ]                    ← primary, disabled unless canSaveName; progress while saving
EMAIL ADDRESS
  Email address [rfreyd@…  ]  <error>  ← read only + "Your account has no password…" when !hasPassword
  Change it and we will ask you to confirm the new one. We ask for a credential first.
  [ Save this address ]               ← → password alert
DELETE YOUR ACCOUNT
  [ Delete your account ]             ← destructive outlined; → sheet (or no-password text)
  Everything you have put in Monica is deleted with it: …
```

- Failures (offline, refused, too many attempts) show under the group they belong to, announced.
- Notices ("Saved.", "Your photo has been updated.", "Your photo has been removed.", "We sent a message
  to %@ to confirm it.") are announced and shown inline under their group.
- Password alert: title "Your password", message "Enter it to confirm it is you." (+ error line),
  `SecureField`, "Save this address" / "Cancel".

## Delete your account (`Monica/Profile/DeleteAccountSheetView.swift`)

Sheet, `.medium` and `.large` detents, drag indicator. Title "Delete your account?" (header), warning,
the subscription line when `hasSubscription`, "Your password" `SecureField` with help "Enter it to
confirm it is you." and its error, account error, "Delete my account" (destructive, disabled while the
password is empty or running), "Cancel". Not dismissible while deleting.

## Welcome screen

`SignOutReason.accountDeleted` → "Your account has been deleted." in the place of the expired-session
message.
