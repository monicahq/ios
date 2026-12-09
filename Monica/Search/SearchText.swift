// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// The words of a search, how they match and how they are shown. Pure functions, shared by the
// online answer (bold) and the offline search of the copy. See
// `specs/008-contact-search/research.md`, R4, R6 and R11.

/// How words are compared: case and accents ignored, as the instance does.
private let searchOptions: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

/// The words of a text, in order, without the spaces between them.
func searchWords(_ text: String) -> [String] {
    text.split(whereSeparator: \.isWhitespace).map(String.init)
}

/// Whether a text holds at least two letters or digits, the least the instance searches for.
func isLongEnough(_ text: String) -> Bool {
    text.lazy.filter { $0.isLetter || $0.isNumber }.prefix(2).count == 2
}

/// Whether every word is found in at least one of the fields, in any order.
func matchesEveryWord(_ words: [String], in fields: [String]) -> Bool {
    words.allSatisfy { word in fields.contains { $0.range(of: word, options: searchOptions) != nil } }
}

/// The text with every occurrence of every word in bold, so the person sees why it was found.
func highlighted(_ text: String, words: [String]) -> AttributedString {
    var result = AttributedString(text)
    for word in words where !word.isEmpty {
        var start = text.startIndex
        while start < text.endIndex, let found = text.range(of: word, options: searchOptions, range: start ..< text.endIndex) {
            if let lower = AttributedString.Index(found.lowerBound, within: result),
               let upper = AttributedString.Index(found.upperBound, within: result)
            {
                result[lower ..< upper].inlinePresentationIntent = .stronglyEmphasized
            }
            start = found.upperBound
        }
    }
    return result
}

/// The name shown for a person: "Unnamed contact" for somebody without one, as on People.
func shownName(_ name: String, locale: Locale) -> String {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    return name.isEmpty ? localizedText("people_unnamed", locale: locale) : name
}

/// The line saying where the words were found: "Employer · Schrute Farms", or the label alone for a
/// link or a sensitive value.
func matchedLine(_ matched: Match) -> String {
    matched.excerpt.map { "\(matched.label) · \($0)" } ?? matched.label
}

/// What VoiceOver reads for one result, as a single element: its name, then whether it is
/// archived, its vault (when shown) and where the words were found.
func rowLabel(_ person: PersonFound, showsVault: Bool, locale: Locale) -> String {
    var parts = [shownName(person.name, locale: locale)]
    if person.isArchived {
        parts.append(localizedText("search_archived", locale: locale))
    }
    if showsVault, !person.vaultName.isEmpty {
        parts.append(String(format: localizedText("search_row_vault %@", locale: locale), locale: locale, person.vaultName))
    }
    if let matched = person.matched {
        if let excerpt = matched.excerpt {
            let format = localizedText("search_row_found %@ %@", locale: locale)
            parts.append(String(format: format, locale: locale, matched.label, excerpt))
        } else {
            parts.append(String(format: localizedText("search_row_found_label %@", locale: locale), locale: locale, matched.label))
        }
    }
    return parts.joined(separator: ", ")
}

/// The people kept on the phone who match every word, offline: in their name, nickname or second
/// line. Sorted by name, each once, never said archived nor where they were found (the copy does
/// not hold that). `vaultNames` gives each vault's name by id.
func offlineMatches(_ kept: [KeptPerson], words: [String], vaultNames: [String: String]) -> [PersonFound] {
    var seen: Set<String> = []
    return kept
        .filter { person in
            let row = person.row
            return matchesEveryWord(words, in: [row.name, row.nickname, row.detail].compactMap(\.self))
        }
        .filter { seen.insert($0.row.id).inserted }
        .sorted { $0.row.name.localizedStandardCompare($1.row.name) == .orderedAscending }
        .map { person in
            PersonFound(
                id: person.row.id,
                name: person.row.name,
                vaultID: person.vaultID,
                vaultName: vaultNames[person.vaultID] ?? "",
                isArchived: false,
                matched: nil
            )
        }
}
