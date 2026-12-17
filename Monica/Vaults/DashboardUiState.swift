// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the dashboard of a vault shows: the vault, each of its sections on its own, which sections
/// are folded, and the vaults of the menu. See `specs/006-vault-dashboard/data-model.md`.
struct DashboardUiState: Equatable {
    var vault: VaultState = .loading
    var sections: [DashboardSectionKind: SectionState] = Dictionary(
        uniqueKeysWithValues: DashboardSectionKind.allCases.map { ($0, .loading) }
    )
    /// The sections folded by the person; every section starts unfolded.
    var folded: Set<DashboardSectionKind> = []
    /// The vaults of the vault menu, in the list's order.
    var vaults: [Vault] = []
    /// The instance address photos are asked under; nil when signed out.
    var photoBase: String?
    /// The faces' photos loaded so far, by address. A face whose photo is not here shows initials.
    var avatars: [URL: Data] = [:]

    /// The sections drawn, in order: a section the instance cannot give (Recently viewed on an older
    /// instance) is left out.
    var shownSections: [DashboardSectionKind] {
        DashboardSectionKind.allCases.filter { sections[$0] != .unavailable }
    }

    /// Since when what is shown is not up to date: the oldest copy shown, nil when all is fresh.
    var staleSince: Date? {
        let sectionDates = sections.values.compactMap(\.staleSince)
        return ([vault.staleSince].compactMap(\.self) + sectionDates).min()
    }

    func isFolded(_ kind: DashboardSectionKind) -> Bool {
        folded.contains(kind)
    }

    /// The face of a person of a section: with their photo's address when they have one and the
    /// vault and the section are known, from the copy too: its photo may be kept on the phone.
    func face(of person: PersonEntry, in kind: DashboardSectionKind) -> Face {
        guard case let .loaded(vault, _) = vault, case .loaded = sections[kind] else {
            return Face(id: person.id, name: person.name)
        }
        return person.face(vaultID: vault.id, base: photoBase)
    }

    /// The addresses of the photos of the faces shown, once each.
    var faceAddresses: [URL] {
        var seen: Set<URL> = []
        return shownSections.flatMap { kind -> [URL] in
            guard case let .loaded(section, _) = sections[kind], case let .people(people) = section.entries else { return [] }
            return people.prefix(DashboardSection.rowsShown).compactMap { face(of: $0, in: kind).avatarURL }
        }
        .filter { seen.insert($0).inserted }
    }
}

/// The vault itself, which names the screen.
enum VaultState: Equatable {
    case loading
    /// The vault, and since when it is not up to date when it is the copy kept on the phone, shown
    /// because the instance could not be reached.
    case loaded(Vault, staleSince: Date?)
    /// The vault was deleted (on the web, by somebody else) since the list was shown.
    case notFound
    case failed(AuthError)

    /// The vault, once known.
    var vault: Vault? {
        if case let .loaded(vault, _) = self {
            vault
        } else {
            nil
        }
    }

    var staleSince: Date? {
        if case let .loaded(_, staleSince) = self {
            staleSince
        } else {
            nil
        }
    }
}

/// One section of the dashboard.
enum SectionState: Equatable {
    case loading
    /// The section, and since when it is not up to date when it is the copy kept on the phone.
    case loaded(DashboardSection, staleSince: Date?)
    /// It could not be loaded and no copy was kept: the message, and a way to try again.
    case failed(AuthError)
    /// The instance cannot give it (too old): the section is left out.
    case unavailable

    var staleSince: Date? {
        if case let .loaded(_, staleSince) = self {
            staleSince
        } else {
            nil
        }
    }
}

extension DashboardSectionKind {
    /// Whether a row of the section opens the page of the contact it names: the people of Favourite
    /// people and Recently viewed, as on the web. See `specs/013-vault-dashboard-contact-links/research.md`, R2.
    var opensContacts: Bool {
        switch self {
        case .favourites, .recent: true
        case .timeline, .attention: false
        }
    }
}
