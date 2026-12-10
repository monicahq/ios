// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Reading the account log and the emails sent as the API writes them.
struct LogDecodingTests {
    private func logs(_ rows: String, total: Int = 2) throws -> ApiPage<LogResource> {
        try JSONDecoder().decode(
            ApiPage<LogResource>.self,
            from: Data(#"{"data":[\#(rows)],"meta":{"page":1,"per_page":50,"total":\#(total)}}"#.utf8)
        )
    }

    private func email(_ attributes: String) throws -> EmailSent {
        let json = #"{"data":{"type":"email_sent","id":"42","attributes":{\#(attributes)}}}"#
        return try JSONDecoder().decode(ApiDocument<EmailSentResource>.self, from: Data(json.utf8)).data.email
    }

    @Test func `a log row reads every field the page shows`() throws {
        let page = try logs(#"""
        {"type":"log","id":"12","attributes":{"author":"Michael Scott","action":"api_key_created",
        "parameters":{"name":"Dundie awards bot"},"description":"Created the API key called Dundie awards bot",
        "source":"web","ip_address":"192.168.1.24","created_at":1756339200}}
        """#)

        #expect(page.items.map(\.entry) == [LogEntry(
            id: "12", author: "Michael Scott", action: "api_key_created",
            description: "Created the API key called Dundie awards bot", ipAddress: "192.168.1.24",
            createdAt: Date(timeIntervalSince1970: 1_756_339_200)
        )])
        #expect(page.total == 2)
        #expect(page.page == 1)
    }

    @Test func `a row of the system has no address`() throws {
        let page = try logs(#"""
        {"type":"log","id":"11","attributes":{"author":"The system","action":"account_created","parameters":null,
        "description":"Created the account","source":"system","ip_address":null,"created_at":1756252800}}
        """#)

        #expect(page.items.first?.entry.ipAddress == nil)
        #expect(page.items.first?.entry.author == "The system")
    }

    @Test func `a row that cannot be read is dropped, not the page`() throws {
        let page = try logs(#"""
        {"type":"log","id":"10","attributes":{"author":"Pam"}},
        {"type":"log","id":"9","attributes":{"author":"Jim","action":"x","description":"Did x","ip_address":null,"created_at":1}}
        """#)

        #expect(page.items.map(\.entry.id) == ["9"])
    }

    @Test(arguments: [
        ("delivered", EmailDeliveryStatus.delivered),
        ("sent", .sent),
        ("bounced", .bounced),
        ("complained", .complained),
        ("deferred", .sent),
    ])
    func `each delivery status reads, an unknown one as on its way`(value: String, status: EmailDeliveryStatus) throws {
        let read = try email(#""subject":"Hi","email_address":"m@d.com","delivery_status":"\#(value)","sent_at":1"#)

        #expect(read.status == status)
    }

    @Test func `an email reads its fields and its copy when one is read`() throws {
        let read = try email(#"""
        "email_type":"new_login","subject":"A sign-in from a new place","body":"<p>Somebody signed in.</p>",
        "email_address":"michael@dundermifflin.com","delivery_status":"delivered","sent_at":1756339200,
        "delivered_at":1756339260,"bounced_at":null,"complained_at":null,"created_at":1756339200
        """#)

        #expect(read == EmailSent(
            id: "42", subject: "A sign-in from a new place", emailAddress: "michael@dundermifflin.com",
            status: .delivered, sentAt: Date(timeIntervalSince1970: 1_756_339_200), body: "<p>Somebody signed in.</p>"
        ))
    }

    @Test func `an old record reads without subject, sending date nor copy`() throws {
        let read = try email(#""subject":null,"body":null,"email_address":"m@d.com","delivery_status":"sent","sent_at":null"#)

        #expect(read.subject == nil)
        #expect(read.sentAt == nil)
        #expect(read.body == nil)
    }

    @Test func `a list row carries no copy`() throws {
        let json = #"""
        {"data":[{"type":"email_sent","id":"41","attributes":{"subject":"Your sign-in link",
        "email_address":"d@d.com","delivery_status":"bounced","sent_at":1756252800}}],"meta":{"page":1,"total":7}}
        """#
        let page = try JSONDecoder().decode(ApiPage<EmailSentResource>.self, from: Data(json.utf8))

        #expect(page.items.map(\.email.body) == [nil])
        #expect(page.total == 7)
    }

    @Test func `the kept parts read back as they were written`() throws {
        let activity = KeptActivity(entries: [LogEntry(
            id: "1", author: "A", action: "b", description: "C", ipAddress: nil, createdAt: Date(timeIntervalSince1970: 5)
        )], total: 9)
        let emails = KeptEmails(emails: [EmailSent(
            id: "2", subject: nil, emailAddress: "e", status: .bounced, sentAt: nil, body: nil
        )], total: 1)

        #expect(try JSONDecoder().decode(KeptActivity.self, from: JSONEncoder().encode(activity)) == activity)
        #expect(try JSONDecoder().decode(KeptEmails.self, from: JSONEncoder().encode(emails)) == emails)
    }
}
