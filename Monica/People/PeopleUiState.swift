// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the People screen of a vault shows: the vault (for the top bar), the filter and search
/// asked, and the people loaded so far. See `specs/007-contacts-list/data-model.md`, "View state".
struct PeopleUiState: Equatable {
    var vault: VaultState = .loading
    /// The vaults of the vault menu, in the list's order.
    var vaults: [Vault] = []
    var filter: ContactFilter = .all
    /// The search field's text, as typed.
    var query = ""
    var list: ListState = .loading
    /// A later page is on its way.
    var isLoadingMore = false
    /// Why the last later page failed; the list then ends with "Try again".
    var pageFailed: AuthError?
    /// The instance address photos are asked under; nil offline or signed out.
    var photoBase: String?
    /// The faces' photos loaded so far, by address. A face whose photo is not here shows initials.
    var avatars: [URL: Data] = [:]

    /// The people shown, in the instance's order.
    var rows: [ContactRow] {
        if case let .loaded(rows, _, _) = list {
            rows
        } else {
            []
        }
    }

    /// Since when the list is not up to date: set when it is the copy kept on the phone.
    var staleSince: Date? {
        if case let .loaded(_, _, staleSince) = list {
            staleSince
        } else {
            nil
        }
    }

    /// Whether the instance holds more people than are loaded, and the next page can be asked.
    var hasMore: Bool {
        guard case let .loaded(rows, total, staleSince) = list else { return false }
        return staleSince == nil && pageFailed == nil && rows.count < total
    }

    /// What an empty list says: nobody in the filter, or nobody found by the search.
    var empty: EmptyState? {
        guard case let .loaded(rows, _, _) = list, rows.isEmpty else { return nil }
        return query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .nobody : .noResults
    }

    /// The people in consecutive groups sharing a first letter, in the instance's order, which is
    /// never changed: a letter can come back (research.md R5).
    var groups: [LetterGroup] {
        var groups: [LetterGroup] = []
        for row in rows {
            let letter = indexLetter(of: row.name, locale: .current)
            if groups.last?.letter == letter {
                groups[groups.count - 1].rows.append(row)
            } else {
                groups.append(LetterGroup(id: row.id, letter: letter, rows: [row]))
            }
        }
        return groups
    }

    /// The letters of the index: each group's letter, once, in the order they first appear.
    var letters: [String] {
        var seen: Set<String> = []
        return groups.map(\.letter).filter { seen.insert($0).inserted }
    }

    /// The letter after `letter` in the index, for VoiceOver's swipe up; the first when none is
    /// chosen; `letter` itself at the end.
    func letter(after letter: String?) -> String? {
        guard let letter, let index = letters.firstIndex(of: letter) else { return letters.first }
        return letters[min(index + 1, letters.count - 1)]
    }

    /// The letter before `letter` in the index, for VoiceOver's swipe down; `letter` itself at the
    /// start.
    func letter(before letter: String?) -> String? {
        guard let letter, let index = letters.firstIndex(of: letter) else { return letters.first }
        return letters[max(index - 1, 0)]
    }

    /// The card the index scrolls to for `letter`: the first holding it.
    func group(for letter: String) -> LetterGroup? {
        groups.first { $0.letter == letter }
    }

    /// The face of a person: with their photo's address only when the list is the instance's answer
    /// (a copy keeps no photo) and they have one.
    func face(of row: ContactRow) -> Face {
        guard let vault = vault.vault, staleSince == nil else { return Face(id: row.id, name: row.name) }
        return row.face(vaultID: vault.id, base: photoBase)
    }
}

/// The people of the list.
enum ListState: Equatable {
    /// Nothing to show yet: no copy, and the instance has not answered.
    case loading
    /// The people loaded, how many the instance holds in all, and since when they are not up to
    /// date when they are the copy kept on the phone.
    case loaded(rows: [ContactRow], total: Int, staleSince: Date?)
    /// No copy and no answer: the message, and a way to try again.
    case failed(AuthError)
}

/// What an empty list says.
enum EmptyState: Equatable {
    /// "Nobody here yet": the vault or the filter holds nobody.
    case nobody
    /// "No Results": the search found nobody.
    case noResults
}

/// Consecutive people sharing a first letter: one card of the list.
struct LetterGroup: Equatable, Identifiable {
    /// Its first person's id, which stays when a page adds people to it.
    let id: String
    let letter: String
    var rows: [ContactRow]
}
