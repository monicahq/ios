// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Two throwaway self-signed client certificates (`CN=Monica Test Client a` and `b`, PKCS#12,
/// passphrase `test`, valid 100 years), made with `openssl` for these tests only. They protect
/// nothing: no instance trusts them.
enum TestCertificate {
    static let passphrase = "test"
    static let aName = "Monica Test Client a"
    static let bName = "Monica Test Client b"

    static var a: Data {
        decode(aBase64)
    }

    static var b: Data {
        decode(bBase64)
    }

    private static func decode(_ text: String) -> Data {
        Data(base64Encoded: text) ?? Data()
    }

    private static let aBase64 =
        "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" +
        "+wICCAA="

    private static let bBase64 =
        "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" +
        "WQICCAA="
}
