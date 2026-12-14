// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct InstanceCertificateChoiceTests {
    @Test(arguments: ["monica.example.com", "https://monica.example.com/", "https://monica.example.com:8443/monica", "my.company.test"])
    func `is offered for a self-hosted address`(draft: String) {
        #expect(showsCertificateChoice(draft))
    }

    @Test(arguments: [
        "", "app.monicahq.com", "https://app.monicahq.com", "HTTPS://APP.MONICAHQ.COM/", "https://app.monicahq.com:443",
        "http://monica.example.com", "not an address", "https://",
    ])
    func `is not offered for the hosted service, plain http or an invalid address`(draft: String) {
        #expect(!showsCertificateChoice(draft))
    }
}
