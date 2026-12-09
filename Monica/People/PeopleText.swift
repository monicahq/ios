// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What a People row says, in the screen's language: decided here, apart from the view, so it is unit
// tested (constitution, principle IV). See `specs/007-contacts-list/contracts/ui.md`.

extension ContactRow {
    /// The name shown: "Unnamed contact" for somebody without one, as the web writes it.
    func shownName(locale: Locale) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? localizedText("people_unnamed", locale: locale) : name
    }

    /// The second line: the vault's first list column, after "Partial contact" for a partial contact.
    func shownDetail(locale: Locale) -> String? {
        guard isPartial else { return detail }
        guard let detail else { return localizedText("people_partial_contact", locale: locale) }
        return String(format: localizedText("people_partial_detail %@", locale: locale), locale: locale, detail)
    }

    /// How long ago they last spoke, in its shortest form: "2w", "—" when never, nothing for the
    /// person's own contact.
    func shownLastSpoke(today: Day, locale: Locale) -> String? {
        guard !isMe else { return nil }
        guard let lastSpoke else { return "—" }
        return shortElapsed(lastSpoke, today: today, locale: locale)
    }

    /// What VoiceOver reads for the row, in the order it is drawn: "Carol Willick, Favourite,
    /// carol@willick.com, Last spoke 5 months ago".
    func spokenLabel(today: Day, locale: Locale) -> String {
        var parts = [shownName(locale: locale)]
        if isFavourite {
            parts.append(localizedText("people_favourite", locale: locale))
        }
        if isMe {
            parts.append(localizedText("people_me", locale: locale))
        }
        if let detail = shownDetail(locale: locale) {
            parts.append(detail)
        }
        if !isMe {
            if let lastSpoke {
                let when = relativeDay(lastSpoke, today: today, locale: locale)
                // "Last spoke 2 weeks ago" reads better with the time lowered, except "Today".
                let lowered = lastSpoke >= today ? when : when.lowercased(with: locale)
                parts.append(String(format: localizedText("people_last_spoke %@", locale: locale), locale: locale, lowered))
            } else {
                parts.append(localizedText("people_last_spoke_never", locale: locale))
            }
        }
        return parts.joined(separator: ", ")
    }
}
