import Foundation

// The answer of `GET /api/v1/vaults/{vault}/search`, as `resources/docs/api/21-search.php`
// describes it. Only the `people` group is read. See
// `specs/008-contact-search/contracts/monica-api.md`.

struct SearchAnswer: Decodable {
    let data: [SearchGroupResource]

    /// The people found: the `people` group's contacts; nobody when it is missing.
    var page: SearchPage {
        guard let people = data.first(where: { $0.group == "people" }) else {
            return SearchPage(people: [], total: 0, nextPage: nil)
        }
        let found = people.results
            .filter { $0.type == "contact" }
            .map { result in
                PersonFound(
                    id: result.id,
                    name: result.name,
                    vaultID: result.vault.id,
                    vaultName: result.vault.name,
                    isArchived: result.archived ?? false,
                    matched: result.matched.map { Match(label: $0.label, excerpt: $0.excerpt) }
                )
            }
        return SearchPage(people: found, total: people.total, nextPage: people.nextPage)
    }
}

/// One group of records found: people, an entity type or life events.
struct SearchGroupResource: Decodable {
    let group: String
    let total: Int
    let nextPage: Int?
    let results: [SearchResultResource]

    private enum CodingKeys: String, CodingKey {
        case group, total, results
        case nextPage = "next_page"
    }
}

/// One record found.
struct SearchResultResource: Decodable {
    let type: String
    let id: String
    let name: String
    let vault: Vault
    let archived: Bool?
    let matched: Matched?

    struct Vault: Decodable {
        let id: String
        let name: String
    }

    struct Matched: Decodable {
        let label: String
        let excerpt: String?
    }
}
