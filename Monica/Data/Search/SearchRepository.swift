import Foundation

/// Asks the instance whom the vault search finds, people only, a page at a time. Keeps nothing:
/// searches are answered by the server (constitution, principle VIII, named exception). See
/// `specs/008-contact-search/contracts/monica-api.md` and `research.md`, R1 and R2.
@MainActor
final class SearchRepository {
    /// How many people a page holds: the instance's default.
    static let pageSize = 25
    /// The longest search the API takes.
    static let longestQuery = 255

    private let sessionManager: SessionManager

    init(sessionManager: SessionManager) {
        self.sessionManager = sessionManager
    }

    /// One page of the people found for `query` from vault `vaultID`, in the instance's order.
    func people(vaultID: String, query: String, scope: SearchScope, page: Int) async throws(ApiError) -> SearchPage {
        let vault = vaultID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? vaultID
        let query = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.longestQuery))
        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "scope", value: scope.rawValue),
            URLQueryItem(name: "group", value: "people"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(Self.pageSize)),
        ]
        // `+` means a space to many servers: send it encoded.
        let queryString = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B") ?? ""
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorized("GET", "/api/v1/vaults/\(vault)/search?\(queryString)")
        } catch {
            throw ApiError(error)
        }
        let answer: SearchAnswer = try response.decoded()
        return answer.page
    }
}
