// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers about the account's log and the emails it sent, as
    /// `resources/docs/api/08-logs.php` and `09-emails-sent.php` describe them. See
    /// `specs/019-account-logs/contracts/monica-api.md` and `research.md`, R11.
    extension FakeMonica {
        /// The account's log and emails, newest first, as the instance keeps them.
        struct AccountLogs: Sendable {
            var entries: [LogEntry] = AccountLogs.sampleEntries
            var emails: [EmailSent] = AccountLogs.sampleEmails
            /// The next request of a page past the first answers 500, once.
            var failsNextPage = false

            /// 60 entries, newest first: a person, a person who left, the system, an unknown key and an
            /// IPv6 address among them.
            static let sampleEntries: [LogEntry] = (1 ... 60).reversed().map { number in
                let createdAt = Date(timeIntervalSince1970: 1_800_000_000 + TimeInterval(number) * 3600)
                return switch number {
                case 60:
                    LogEntry(
                        id: "60", author: "Michael Scott", action: "api_key_created",
                        description: "Created the API key called Dundie awards bot", ipAddress: "192.168.1.24", createdAt: createdAt
                    )
                case 59:
                    LogEntry(
                        id: "59", author: "toby@dundermifflin.com", action: "contact_deleted",
                        description: "Deleted the contact Jan Levinson", ipAddress: "2001:0db8:85a3:0000:0000:8a2e:0370:7334",
                        createdAt: createdAt
                    )
                case 58:
                    LogEntry(
                        id: "58", author: "The system", action: "reminder_sent",
                        description: "Sent the reminder for Pam's birthday", ipAddress: nil, createdAt: createdAt
                    )
                case 57:
                    LogEntry(
                        id: "57", author: "Michael Scott", action: "a_brand_new_action",
                        description: "Did something new", ipAddress: "10.0.0.1", createdAt: createdAt
                    )
                default:
                    LogEntry(
                        id: String(number), author: "Michael Scott", action: "vault_updated",
                        description: "Updated the vault Personal", ipAddress: "192.168.1.24", createdAt: createdAt
                    )
                }
            }

            /// 7 emails, most recent first, with each status, a missing subject and a missing copy.
            static let sampleEmails: [EmailSent] = [
                email("7", "A sign-in from a new place", .delivered, body: """
                <html><head><style>p { color: red; }</style></head><body><h1>Hello Michael</h1>\
                <p>Somebody signed in to your account from a device we have not seen before.</p>\
                <table><tr><td>Device</td><td>iPhone</td></tr><tr><td>Place</td><td>Scranton &amp; around</td></tr></table>\
                <p>If it was not you, change your password:<br>Settings &rsaquo; Security</p></body></html>
                """),
                email("6", "Your sign-in link", .sent, body: "<p>Your link to sign in.</p>"),
                email("5", "Your sign-in link", .bounced, body: "<p>Your link to sign in.</p>"),
                email("4", "Reminder: Pam's birthday", .complained, body: "<p>It is Pam&#39;s birthday today.</p>"),
                email("3", nil, .delivered, body: "<p>An email from long ago.</p>"),
                email("2", "Your password was changed", .delivered, body: nil),
                email("1", "Welcome to Monica", .delivered, body: "<p>Welcome!</p>"),
            ]

            private static func email(_ id: String, _ subject: String?, _ status: EmailDeliveryStatus, body: String?) -> EmailSent {
                EmailSent(
                    id: id, subject: subject, emailAddress: "michael@dundermifflin.com", status: status,
                    sentAt: id == "3" ? nil : Date(timeIntervalSince1970: 1_800_000_000 + TimeInterval(Int(id) ?? 0) * 86400), body: body
                )
            }
        }

        /// The log, the emails sent, or one email, answered here; nil for any other route.
        func accountLogs(_ request: Request, settings: Settings) -> Answer? {
            let path = request.url.path()
            guard request.method == "GET", path.contains("/api/v1/logs") || path.contains("/api/v1/emails-sent") else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            let query = URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let page = max(1, query.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1)
            let perPage = min(100, max(1, query.first { $0.name == "per_page" }?.value.flatMap(Int.init) ?? 25))
            if page > 1, settings.accountLogs.failsNextPage {
                state.withLock { $0.settings.accountLogs.failsNextPage = false }
                return .json(500, #"{"message":"Server Error"}"#)
            }
            let logs = settings.accountLogs
            if path.hasSuffix("/api/v1/logs") {
                return .json(200, Self.page(logs.entries, page: page, perPage: perPage, json: Self.json))
            }
            if path.hasSuffix("/api/v1/emails-sent") {
                return .json(200, Self.page(logs.emails, page: page, perPage: perPage) { Self.json($0, withBody: false) })
            }
            let id = path.split(separator: "/").last.map(String.init) ?? ""
            guard path.hasSuffix("/api/v1/emails-sent/\(id)"), let email = logs.emails.first(where: { $0.id == id }) else {
                return Self.notFound
            }
            return .json(200, #"{"data":\#(Self.json(email, withBody: true))}"#)
        }

        private static func page<Item>(_ items: [Item], page: Int, perPage: Int, json: (Item) -> String) -> String {
            let rows = items.dropFirst((page - 1) * perPage).prefix(perPage).map(json)
            return #"{"data":[\#(rows.joined(separator: ","))],"meta":{"page":\#(page),"per_page":\#(perPage),"total":\#(items.count)}}"#
        }

        private static func json(_ entry: LogEntry) -> String {
            let address = entry.ipAddress.map(text) ?? "null"
            return #"""
            {"type":"log","id":"\#(entry.id)","attributes":{"author":\#(text(entry.author)),"action":\#(text(entry.action)),\#
            "parameters":null,"description":\#(text(entry.description)),"source":"web","ip_address":\#(address),\#
            "created_at":\#(Int(entry.createdAt.timeIntervalSince1970))}}
            """#
        }

        private static func json(_ email: EmailSent, withBody: Bool) -> String {
            let sentAt = email.sentAt.map { String(Int($0.timeIntervalSince1970)) } ?? "null"
            let body = withBody ? #""body":\#(email.body.map(text) ?? "null"),"# : ""
            return #"""
            {"type":"email_sent","id":"\#(email.id)","attributes":{"email_type":"new_login",\#
            "subject":\#(email.subject.map(text) ?? "null"),\#(body)"email_address":\#(text(email.emailAddress)),\#
            "delivery_status":"\#(email.status.rawValue)","sent_at":\#(sentAt),"delivered_at":null,"bounced_at":null,\#
            "complained_at":null,"created_at":\#(sentAt)}}
            """#
        }
    }
#endif
