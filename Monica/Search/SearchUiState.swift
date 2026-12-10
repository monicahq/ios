// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the Search screen shows: the text and scope asked, and what the search answered. See
/// `specs/008-contact-search/data-model.md`, "View state", and `contracts/ui.md`.
struct SearchUiState: Equatable {
    /// The vault the screen was opened from.
    let vaultID: String
    /// The search field's text, as typed, at most `SearchRepository.longestQuery` characters.
    var query = ""
    var scope: SearchScope = .vault
    var phase: SearchPhase = .idle
    /// A search for the current text is on its way while earlier results stay shown.
    var isSearching = false
    /// A later page is on its way.
    var isLoadingMore = false
    /// Why the last later page failed; the list then ends with "Try Again".
    var pageFailed: AuthError?
    /// The text, scope and moment of the answer shown: what the count line and VoiceOver speak
    /// about, which do not change while a newer text is typed (`specs/008-contact-search`).
    var answered = Answered()

    /// The words typed, set in bold in the results.
    var words: [String] {
        searchWords(query)
    }

    /// The text as it is searched: without the spaces around it.
    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The text of the answer shown, as quoted: without the spaces around it.
    private var answeredQuery: String {
        answered.query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether each row says its vault: when every vault is searched.
    var showsVault: Bool {
        scope == .account
    }

    /// The people shown, online or offline.
    var people: [PersonFound] {
        switch phase {
        case let .found(people, _, _), let .offline(people, _): people
        default: []
        }
    }

    /// Whether the instance holds more people than are shown, and the next page can be asked.
    var hasMore: Bool {
        guard case .found(_, _, .some) = phase else { return false }
        return pageFailed == nil && !isLoadingMore
    }

    /// The line above the results: "3 results for “farms” in this vault".
    func countLine(locale: Locale) -> String? {
        guard case let .found(_, total, _) = phase else { return nil }
        let key = answered.scope == .vault ? "search_count_vault %lld %@" : "search_count_account %lld %@"
        return String(format: localizedText(key, locale: locale), locale: locale, total, answeredQuery)
    }

    /// "Nothing matches “farms”".
    func nothingTitle(locale: Locale) -> String {
        String(format: localizedText("search_nothing %@", locale: locale), locale: locale, answeredQuery)
    }

    /// What to try when nobody was found, by scope.
    var nothingHint: LocalizedStringResource {
        answered.scope == .vault ? "search_nothing_hint_vault" : "search_nothing_hint_account"
    }

    /// Offline, nobody kept on the phone matches: "Nobody kept on this iPhone matches “farms”."
    func offlineNothing(locale: Locale) -> String {
        String(format: localizedText("search_offline_nothing %@", locale: locale), locale: locale, answeredQuery)
    }

    /// What VoiceOver says when an answer comes or the phase changes; nil while searching. The
    /// offline notice counts from the moment of the answer, so it is said once.
    func announcement(locale: Locale) -> String? {
        switch phase {
        case .idle: localizedText("search_idle_title", locale: locale)
        case .tooShort: localizedText("search_too_short", locale: locale)
        case .searching: nil
        case .found: countLine(locale: locale)
        case .nothing: nothingTitle(locale: locale)
        case let .offline(people, since):
            [offlineNotice(since: since, now: answered.date, locale: locale), people.isEmpty ? offlineNothing(locale: locale) : nil]
                .compactMap(\.self).joined(separator: " ")
        case .needsConnection: localizedText("search_needs_connection", locale: locale)
        case .unavailable: localizedText("search_unavailable_title", locale: locale)
        case let .failed(error): localizedText(error.message.key, locale: locale)
        }
    }
}

/// The text, scope and moment of an answer.
struct Answered: Equatable {
    var query = ""
    var scope: SearchScope = .vault
    var date = Date.distantPast
}

/// The notice above results found offline: partial, and since when.
func offlineNotice(since: Date, now: Date, locale: Locale) -> String {
    String(format: localizedText("search_offline_notice %@", locale: locale), locale: locale, relativeTime(since, now: now, locale: locale))
}

/// What the search answered.
enum SearchPhase: Equatable {
    /// Nothing typed yet.
    case idle
    /// Fewer than two letters or digits typed: nothing is asked.
    case tooShort
    /// The first answer for the text is awaited, with nothing to show yet.
    case searching
    /// The people the instance found, the pages loaded so far, how many in all and the next page.
    case found(people: [PersonFound], total: Int, nextPage: Int?)
    /// The instance found nobody.
    case nothing
    /// The instance could not be reached: the people kept on the phone who match (maybe nobody),
    /// and since when that copy dates.
    case offline(people: [PersonFound], since: Date)
    /// Offline, with no copy kept to search.
    case needsConnection
    /// The instance's search engine is down.
    case unavailable
    /// Any other failure, with its message.
    case failed(AuthError)
}
