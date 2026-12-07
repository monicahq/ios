# Contract: the favourite star on a contact's page

Screen: the contact's page header (`ContactHeaderView`), defined by `specs/009-contact-view/contracts/ui.md`.
This contract replaces only its star badge.

## Looks

- Always drawn at the face's bottom trailing corner, 30 pt circle with a 3 pt ring of the page colour,
  as today; fixed size whatever the text size (the face is capped).
- **Favourite**: `star.fill` in `Color.onFavourite` on `Color.favourite` (unchanged).
- **Not a favourite**: `star` (outlined) in `Color.groupedMuted` on `Color.groupedCard`, with a
  `Color.faceOutline` ring; star and ring at least 3:1 against the page and the card, light and dark.
- **Saving**: the circle of the current state, with a small `ProgressView` in place of the star;
  inactive.
- Change between filled and outlined: a short cross-fade; none with Reduce Motion.
- Touch target: 44 × 44 pt centred on the badge.

## VoiceOver

Two elements, in this order: the face (unchanged: "Chandler Bing, favourite" / "Ross Geller", image),
then the star button.

| State | Label | Traits | Value |
| --- | --- | --- | --- |
| not a favourite | "Add Ross Geller to favourites" | button | — |
| favourite | "Remove Chandler Bing from favourites" | button, selected | — |
| saving | same label as the state shown | button, not enabled | — |

Announcements: "Marked as a favourite." / "No longer a favourite." after a confirmed change; the
failure message when one appears.

## Failure message

A card under the quick actions, the same as the "no app" notice (text, then a 44 pt Dismiss button
"Dismiss"), never covering the page:

- offline: "Monica cannot be reached. The favourite was not changed."
- other: "The favourite could not be changed."

Disappears when dismissed or on the next tap of the star.

## Strings (String Catalog, en / fr)

| Key | English | French |
| --- | --- | --- |
| `contact_add_to_favourites %@` | Add %@ to favourites | Ajouter %@ aux favoris |
| `contact_remove_from_favourites %@` | Remove %@ from favourites | Retirer %@ des favoris |
| `contact_marked_favourite` | Marked as a favourite. | Cette personne est dans vos favoris. |
| `contact_no_longer_favourite` | No longer a favourite. | Cette personne n’est plus dans vos favoris. |
| `contact_favourite_offline` | Monica cannot be reached. The favourite was not changed. | Monica est injoignable. Le favori n’a pas été modifié. |
| `contact_favourite_failed` | The favourite could not be changed. | Le favori n’a pas pu être modifié. |

The first four reuse the web app's wording (`lang/en.json`, `lang/fr_FR.json`).

## Screen inputs

`ContactScreen` gains `onToggleFavourite: () -> Void` and `onDismissFavouriteMessage: () -> Void`;
`ContactHeaderView` gains `isSaving: Bool` and `onToggleFavourite: () -> Void`. Everything else is read
from `state.favourite` and `state.contact`.
