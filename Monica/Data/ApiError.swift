// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What a call to the API can end with besides success, as repositories report it. Kept apart from
/// `AuthError` because a refusal carries the instance's own words, not one of the app's messages.
enum ApiError: Error, Equatable {
    /// The request did not get an answer the app can use: network, ended session, not allowed...
    case failed(AuthError)
    /// The record was deleted, belongs to somebody else, or never existed (404).
    case notFound
    /// The instance refused what was sent (422), and said why.
    case invalid(Refusal)

    init(_ error: AuthError) {
        self = .failed(error)
    }
}

/// Why the instance refused a request: its general message, and the first message of each field it
/// names, written in the person's language by the instance.
struct Refusal: Equatable {
    let message: String
    let fields: [String: String]

    /// The refusal a 422 answer describes, or nil when the body is not one.
    init?(json data: Data) {
        guard let body = try? JSONDecoder().decode(Body.self, from: data) else { return nil }
        message = body.message
        fields = (body.errors ?? [:]).compactMapValues(\.first)
    }

    init(message: String, fields: [String: String] = [:]) {
        self.message = message
        self.fields = fields
    }

    private struct Body: Decodable {
        let message: String
        let errors: [String: [String]]?
    }
}

extension MonicaClient.Response {
    /// The value this answer holds, or the error its status stands for, as every repository reads
    /// an answer of the API.
    func decoded<Value: Decodable>() throws(ApiError) -> Value {
        switch status {
        case 200 ..< 300:
            guard let value = try? JSONDecoder().decode(Value.self, from: data) else {
                throw .failed(.unexpectedAnswer)
            }
            return value
        case 403:
            throw .failed(.notAllowed)
        case 404:
            throw .notFound
        case 422:
            guard let refusal = Refusal(json: data) else { throw .failed(.unexpectedAnswer) }
            throw .invalid(refusal)
        case 429:
            throw .failed(.tooManyAttempts)
        case 503:
            throw .failed(.unavailable)
        default:
            throw .failed(.unexpectedAnswer)
        }
    }

    /// Nothing, when the answer says the request succeeded (a 204 has no body), or the error its
    /// status stands for, as `decoded()` reads it.
    func succeeded() throws(ApiError) {
        guard !(200 ..< 300).contains(status) else { return }
        let _: AnyPresence = try decoded()
    }
}
