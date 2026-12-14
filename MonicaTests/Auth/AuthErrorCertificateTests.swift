// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct AuthErrorCertificateTests {
    @Test func `a client certificate the instance wants is told apart from the server's own`() {
        #expect(AuthError(URLError(.clientCertificateRequired)) == .certificateRequired)
        #expect(AuthError(URLError(.clientCertificateRejected)) == .certificateRejected)
        #expect(AuthError(URLError(.serverCertificateUntrusted)) == .certificate)
        #expect(AuthError(URLError(.secureConnectionFailed)) == .certificate)
    }

    @Test(arguments: [AuthError.certificateRequired, .certificateRejected, .certificateUnavailable])
    func `a certificate problem is a connection problem, never a reason to end the session`(error: AuthError) {
        #expect(error.isNetwork)
    }

    @Test func `the server's own certificate problem is not a connection problem`() {
        #expect(!AuthError.certificate.isNetwork)
    }

    @Test(arguments: ["auth_error_certificate_required", "auth_error_certificate_rejected", "auth_error_certificate_unavailable"])
    func `each message exists in English and French`(key: String) {
        for language in ["en", "fr"] {
            let path = Bundle.main.path(forResource: language, ofType: "lproj")
            let bundle = path.flatMap { Bundle(path: $0) }
            let text = bundle?.localizedString(forKey: key, value: "missing", table: nil)
            #expect(text != nil && text != "missing" && text != key)
        }
    }

    @Test func `each certificate error has its own message`() {
        let messages = [AuthError.certificateRequired, .certificateRejected, .certificateUnavailable, .certificate]
            .map { String(localized: $0.message) }
        #expect(Set(messages).count == 4)
    }
}
