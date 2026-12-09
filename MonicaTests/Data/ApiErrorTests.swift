// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ApiErrorTests {
    @Test func `a refusal keeps the message and the first message of each field`() throws {
        let body = Data("""
        {"message":"The name is too long.","errors":{"name":["The name is too long.","Second"],"colour":["Unknown colour."]}}
        """.utf8)

        let refusal = try #require(Refusal(json: body))

        #expect(refusal.message == "The name is too long.")
        #expect(refusal.fields == ["name": "The name is too long.", "colour": "Unknown colour."])
    }

    @Test func `a refusal without field errors has no fields`() throws {
        let refusal = try #require(Refusal(json: Data(#"{"message":"No."}"#.utf8)))

        #expect(refusal == Refusal(message: "No."))
    }

    @Test func `a body that is not a refusal is not one`() {
        #expect(Refusal(json: Data("<html>Oops</html>".utf8)) == nil)
    }

    @Test func `a 503 answer is the instance unable to answer for a moment`() {
        let response = MonicaClient.Response(status: 503, data: Data(#"{"message":"Search is unavailable right now"}"#.utf8))

        #expect(throws: ApiError.failed(.unavailable)) {
            let _: [String] = try response.decoded()
        }
        #expect(AuthError.unavailable.message.key == "auth_error_unavailable")
    }

    @Test func `a 429 answer is too many attempts`() {
        let response = MonicaClient.Response(status: 429, data: Data(#"{"message":"Too Many Attempts."}"#.utf8))

        #expect(throws: ApiError.failed(.tooManyAttempts)) {
            let _: [String] = try response.decoded()
        }
        #expect(AuthError.tooManyAttempts.message.key == "auth_error_too_many_attempts")
    }

    @Test func `an auth error stands for a failure`() {
        #expect(ApiError(.unreachable) == .failed(.unreachable))
    }
}

struct ApiErrorSucceededTests {
    @Test func `an answer without a body succeeds`() throws {
        try MonicaClient.Response(status: 204, data: Data()).succeeded()
        try MonicaClient.Response(status: 200, data: Data(#"{"data":{}}"#.utf8)).succeeded()
    }

    @Test func `the other answers are the errors decoding reads`() {
        #expect(throws: ApiError.notFound) { try MonicaClient.Response(status: 404, data: Data(#"{"message":""}"#.utf8)).succeeded() }
        #expect(throws: ApiError.invalid(Refusal(message: "No.", fields: ["contact": "No."]))) {
            try MonicaClient.Response(status: 422, data: Data(#"{"message":"No.","errors":{"contact":["No."]}}"#.utf8)).succeeded()
        }
        #expect(throws: ApiError.failed(.unavailable)) { try MonicaClient.Response(status: 503, data: Data()).succeeded() }
    }
}
