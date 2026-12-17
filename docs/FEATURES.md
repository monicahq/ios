<!--
SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>

SPDX-License-Identifier: MPL-2.0
-->

# Features

Chronological list of every feature and improvement. Maintained with the `feature-documentator` skill.

* App: Added the welcome screen, in English and French, with the Monica light and dark theme.
* App: Added the instance sheet to choose the Monica server, kept on the device.
* App: Log in and sign up on the official or a self-hosted Monica, through the instance's own pages in iOS's sign-in sheet; the session stays signed in, renews itself and can be logged out, and saving an instance checks it first. Release builds only talk to HTTPS instances.
* Vaults: Logging in or signing up now opens the list of your vaults, with each vault's colour, initial, name, number of contacts and the default badge, in Liquid Glass.
* Vaults: Added the empty state for an account with no vault, with a button to create the first one.
* Vaults: Pull down, or use the Refresh action, to reload the list.
* Vaults: Tapping a vault opens a first vault screen with its name and description.
* Vaults/new: Added creating a vault with a name, a description, one of the eight colours and the default choice, showing the instance's own message when it refuses.
* Account: Your initials open a sheet with your name, the instance, instance settings and log out, replacing the placeholder home.
* Vaults: The list of vaults and each vault open at once from a copy kept on the phone, then update from the instance.
* Vaults: Without a connection, the list and every vault stay readable, with "Not up to date. Last updated 3 hours ago."
* App: The copy kept on the phone is protected, never backed up, and erased at every sign-out, instance switch or ended session, and after 30 days without reaching the instance.
* Vaults: The vaults come in the same order as on the web, the one opened last first.
* Vaults: Each card says when the vault was last opened, or that it never was.
* Vaults: Each card shows up to four of the vault's newest people, with their photo or initials, then "and N more".
* Vaults: An empty vault says "Nobody in it yet".
* Vaults: Each card counts the dates this month, overdue ones included.
* Vaults: Without a connection, cards keep their details and show initials instead of photos, which are never kept on the phone.
* Vault: Opening a vault now shows its dashboard, as on the web, under a floating bar with your initials, the vault menu and search.
* Vault: The Timeline section shows the three latest life events, with when they happened and who was there.
* Vault: The Needs your attention section shows the next reminder dates, overdue ones first and marked.
* Vault: The Favourite people section shows your favourites with their photo or initials.
* Vault: The Recently viewed section shows the people you opened last, and is hidden on an instance too old to list them.
* Vault: Each section folds and unfolds, says when it is empty, and can be tried again on its own when it fails.
* Vault: The vault menu switches to another vault or goes back to all your vaults.
* Vault: The tab bar shows Dashboard, People, Things and Knowledge, with only Dashboard available for now.
* Vault: Without a connection, the dashboard stays readable from the copy on the phone, with "Not up to date".
* People: The People tab lists everybody in the vault, sorted by name, under a letter for each group, with their photo or initials, the first value of the vault's list columns and when you last spoke.
* People: Your own contact and your favourites are marked, and partial contacts say so.
* People: The list loads a hundred people at a time as you scroll, and a failed page can be tried again.
* People: Search finds people by name or nickname as you type, and says when nobody matches.
* People: The Everybody, Favourites and Partial filters narrow the list, within the search.
* People: The letter index on the right jumps to a letter, and VoiceOver can swipe through it.
* People: Without a connection, the list stays readable and searchable from the copy on the phone, with "Not up to date".
* Vault: The People tab is now available, and switching vault keeps the tab shown.
* Vault: The add button now reads "Add somebody".
* Search: The dashboard's search button opens the vault's search, as the web's Search page, for people.
* Search: It finds people by their name, by what is written on them and by the people linked to them, and says where the words were found, in bold.
* Search: It searches as you type, after a short pause or at once with the Search key, from two letters or digits.
* Search: "This vault" or "Every vault", each person then showing their vault; archived people are marked; more results load as you scroll.
* Search: Without a connection, the people kept on the phone by People are searched by name and details, with a notice that the results are partial and since when.
* Search: When the instance's search engine is down, the web's "Search is unavailable right now" shows.
* App: An instance that cannot answer for a moment (maintenance) now says so on every screen.
* Contact: Tapping a person in People or in Search opens their page, as on the web, with their photo or initials, name, age, favourite star and whether they are partial, archived or you.
* Contact: The page says when you were last in touch, how many reminders wait for an answer and which template describes the contact.
* Contact: Call, Message and Mail open the phone, Messages and Mail with the contact's first number and email, and say so when no app can open them.
* Contact: The tabs follow the contact's template: Overview, one tab per template page with how many fields are filled, then Relationships with how many there are.
* Contact: Each template page shows its sections and fields as the instance renders them, whatever their type, with repeating fields row by row, hidden fields marked and empty ones saying "Not recorded".
* Contact: Phone numbers, email addresses and web addresses in a template page open the matching app.
* Contact: The Reminders block lists the dates waiting for an answer, filtered by All, Overdue, Today and Upcoming, with how often each comes back.
* Contact: The Immediate family block shows parents, partners and children, each opening their own page.
* Contact: The Groups block shows the contact's groups and since when, and is hidden when groups are switched off on the instance.
* Contact: The Life events block shows the five latest events by year, with where and with whom.
* Contact: The Relationships tab lists every relationship by type, current ones first, ended ones marked.
* Contact: Each block loads on its own and can be tried again alone when it fails, and a contact deleted meanwhile says it cannot be found.
* Contact: The vault's tab bar stays at the bottom of the page and goes back to the vault's tabs.
* Contact: Without a connection, the page stays readable from the copy on the phone, with "Not up to date".
* Contact: A template page now groups its fields in titled cards, with the template's headings, help texts and dividers.
* Contact: Multiple choice fields show each choice as a pill, and dates with a reminder show a bell.
* Contact: Phone numbers, email addresses, web addresses and addresses are links that call, write, open the site or give directions in Maps.
* Contact: A field holding another contact or a record shows its name and kind, and a contact opens their page.
* Contact: Repeating fields show each row as a box titled by its first value.
* Contact: Files show their kind and size and open in a preview; images show as thumbnails and open full screen, swiping from one to the next.
* Contact: A page with nothing in it says so, with the web's words.
* Contact: The star on a contact's face marks them as a favourite or takes the mark off, once the instance confirms it, and says why when it cannot.
* Vault: Tapping a person under Favourite people or Recently viewed on the dashboard opens their page, and Recently viewed lists them first when you come back.
* Contact: Edit, at the top of a contact's page, opens "Edit contact", as on the web, also without a connection, saying since when the copy dates.
* Contact: "Change the name" changes the prefix, first, middle and last names, the suffix, the order the name reads in, the nickname and the name before marriage; only what changed is sent, and a part the instance refuses says why under it.
* Contact: "Delete contact" sends the contact to the vault's trash after a confirmation, closes their page and forgets them on the phone; the contact that represents you stays, with the web's reason.
* Contact: "See the whole timeline" opens the contact's whole timeline: upcoming life events first, then the past by year, each heading with its full count.
* Contact/timeline: The next 30 life events load by themselves when you reach the end of the list, with "Try again" when they cannot.
* Contact/timeline: The timeline shows at once what the phone kept, says since when it is not up to date offline, and refreshes when pulled down.
* Contact: Each section of a contact's page has a pencil beside its title, opening a sheet to edit that section in a native form.
* Contact: Every field edits with its own control: text, long text, number with its bounds, duration in hours and minutes, yes or no, a single choice from a menu or a list, several choices with a checkmark and new choices typed in.
* Contact: Emails, phones and addresses keep their label (Mobile, Work, or your own words), and an address picks its country from a searchable list with your favourites first.
* Contact: A date edits with the system date picker, a birthday can be saved without its year, and the reminder under a date can be turned on, changed or removed in the same save.
* Contact: Repeating fields add and remove rows within their limits, a relation is chosen through a search of the vault's people or records, and files and photos can be replaced or removed.
* Contact: Saving sends only what changed in one go; a refusal shows the instance's words under each field, offline keeps everything typed with Try again, and the page reloads once saved.
* Contact: A field the app cannot edit yet shows its value and says to edit it on the web; leaving with unsaved changes asks first.
* Account: Your initials now open the settings menu, a panel from the left with your photo, name and address, the settings of the web grouped as there, the instance and Log out.
* Account: Settings not built yet are listed in the menu and marked "Not available yet."
* Account: The account button shows your photo when you have one.
* Profile: Added the Profile page, to change your first and last name.
* Profile: Choose a photo from the library or remove it; photos are made smaller before they are sent.
* Profile: Change your email address after typing your password; the new address works once confirmed from its inbox.
* Profile: Delete your account after typing your password, which signs you out and erases the copy on the phone.
* Profile: Without a connection, the page stays readable from the copy on the phone, with "Not up to date".
* Preferences: Added the Preferences page to the settings menu, showing your language, formats, links, list of vaults and time zone as the web has them.
* Preferences: Change your language, time, date and number formats and links, each saved at once, with the web's examples and a preview line.
* Preferences: Show or skip the list of vaults on the web.
* Preferences: Find your time zone by city or country, or take the phone's with "Use my device".
* Preferences: A note says these preferences apply to Monica on the web and its emails, while the app follows the phone.
* Preferences: On an older instance, only the list of vaults and "Use my device" can be changed, and the other rows say the instance needs updating.
* Preferences: Without a connection, the page stays readable from the copy on the phone, with "Not up to date", and changes are disabled.
* Logs: Added the Logs page to the settings menu, showing the account's activity, newest first, with who did what, when and from which address.
* Logs: Load more adds older entries of the activity, never showing one twice.
* Logs: The emails sent section shows the five most recent emails with their delivery status in words.
* Logs: Open an email sent to read its copy as plain text, without its links.
* Logs: Browse all emails opens every email sent, most recent first.
* Logs: Without a connection, the page, the emails and any email already opened stay readable from the copy on the phone, with "Not up to date".
* Knowledge: The Knowledge tab of a vault now opens, showing how many folders, notes and lists it holds.
* Knowledge: Each folder shows its notes and lists together, sorted by title, a note saying when it was last edited.
* Knowledge: A list is shown dimmed and marked "Not in the app yet", as lists cannot be opened in the app yet.
* Knowledge: Tapping a note opens it, with its folder, when it was edited and its text: headings, lists, tasks, quotes, code, rules, tables and links.
* Knowledge: HTML written in a note stays plain text, an image shows its description only, and only web links open, in the browser.
* Knowledge: Without a connection, the folders and every note already opened stay readable from the copy on the phone, with "Not up to date".
* Vaults: The vault switcher at the top of a vault now opens a full-width sheet listing your vaults, their contacts count and the current one checked, instead of a small menu, so long names stay readable.
* Vaults: The tab bar at the bottom of a vault now shows only icons, without the text under them. VoiceOver still reads each name, and the current tab keeps its filled icon.
* Instance: An instance behind a proxy that requires a client certificate can now be used: the instance sheet offers an optional Client certificate, chosen from a .p12 file with its passphrase, presented to that instance only and forgotten when the instance changes.
* Instance: When the instance requires, refuses or can no longer find the certificate, the sheet says so and offers to choose another one, without signing you out.
* Account: The settings menu no longer lists Notifications, Export and import and Billing, which opened nothing yet, nor the Account heading that stood above Billing.
* Contact: The people linked to a contact (partner, parents, children, friends) now show their profile photo in the Relationships tab and the Immediate family block, with their initials when they have none; photos are never kept in the copy used without a connection.
* Photos: Photos of contacts, your own photo and the pictures in a contact's pages now show without a connection and after the app is reopened, instead of only initials; they appear at once when you come back to a screen, are kept only in the protected copy of your data (never backed up, erased when you sign out and after 30 days without contact), and a photo received less than an hour ago is not downloaded again.
