// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers about the signed-in person: their profile, their photo, their
    /// address and the deletion of their account, as `resources/docs/api/03-profile.php` describes
    /// them since monicahq/monica#8163. See `specs/017-settings-menu-profile/contracts/monica-api.md`.
    /// Errors the person cannot cause from the app (a payment provider down) are forced with
    /// `Settings.override`.
    extension FakeMonica {
        /// The person the fake's account belongs to.
        struct Person: Sendable {
            var firstName = "Michael"
            var lastName = "Scott"
            var email = "michael.scott@dundermifflin.com"
            var emailVerified = true
            var nameOrder = "given_first"
            /// The photo's bytes; nil without a photo.
            var photo: Data?
            /// Nil for an account that signs in only with a passkey.
            var password: String? = "secret"
            var uploadsAvailable = true
            var hasSubscription = false
            /// Addresses other people of the instance sign in with.
            var takenEmails: Set<String> = ["dwight.schrute@dundermifflin.com"]
            var updatedAt: TimeInterval = 1_756_339_200
            /// Set once the account was deleted.
            var isDeleted = false
            /// The preferences, as a new account on the web has them.
            var locale: String?
            var timeFormat = "24"
            var dateFormat: String?
            var numberFormat: String?
            var usesReadableAddresses = true
            var showsVaultList = true
            var timezone = "Europe/Paris"
            /// False plays an instance older than monicahq/monica#8176: no `uses_readable_addresses`, and
            /// 404 on `/me/preferences`, `/languages` and `/timezones`.
            var hasPreferencesAPI = true
        }

        /// `GET /api/v1/me` as the instance writes it for `person`.
        static func meJSON(_ person: Person, base: String) -> String {
            let photo = person.photo == nil ? "null" : "\"\(base)/api/v1/me/photo/96\""
            let readable = person.hasPreferencesAPI ? "\"uses_readable_addresses\":\(person.usesReadableAddresses)," : ""
            return """
            {"data":{"type":"user","id":"1","attributes":{"first_name":\(text(person.firstName)),\
            "last_name":\(text(person.lastName)),"email":\(text(person.email)),"email_verified":\(person.emailVerified),\
            "name_order":"\(person.nameOrder)","has_photo":\(person.photo != nil),"has_password":\(person.password != nil),\
            "uploads_available":\(person.uploadsAvailable),"has_subscription":\(person.hasSubscription),\
            "locale":\(optional(person.locale)),"timezone":\(text(person.timezone)),"time_format":\(text(person.timeFormat)),\
            "date_format":\(optional(person.dateFormat)),"number_format":\(optional(person.numberFormat)),\
            \(readable)"shows_vault_list":\(person.showsVaultList),\
            "updated_at":\(Int(person.updatedAt))},"links":{"self":"\(base)/api/v1/me","photo":\(photo)}}}
            """
        }

        /// A change of the profile, or the photo, answered here; nil for any other route (the read of
        /// `/api/v1/me` stays with the sign-in routes).
        func profile(_ request: Request, settings _: Settings) -> Answer? {
            let fullPath = request.url.path()
            guard let range = fullPath.range(of: "/api/v1/me", options: .backwards) else { return nil }
            let route = String(fullPath[range.upperBound...])
            let base = Self.base(of: request, before: fullPath[..<range.lowerBound])
            guard Self.isProfileRoute(request.method, route) else { return nil }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            return state.withLock { state -> Answer in
                var person = state.settings.person
                defer { state.settings.person = person }
                guard !person.isDeleted else { return .json(401, #"{"message":"Unauthenticated."}"#) }
                switch (request.method, route) {
                case ("PUT", ""):
                    return Self.changeName(request.body, person: &person, base: base)
                case ("PUT", "/email"):
                    return Self.changeEmail(request.body, person: &person, base: base)
                case ("DELETE", ""):
                    return Self.deleteAccount(request.body, person: &person)
                default:
                    return Self.photo(request, route: route, person: &person, base: base)
                }
            }
        }

        private static func isProfileRoute(_ method: String, _ route: String) -> Bool {
            switch (method, route) {
            case ("PUT", ""), ("DELETE", ""), ("PUT", "/email"), ("POST", "/photo"), ("DELETE", "/photo"): true
            case let ("GET", photoRoute): photoRoute.hasPrefix("/photo/")
            default: false
            }
        }

        /// Sends, removes or reads the photo.
        private static func photo(_ request: Request, route: String, person: inout Person, base: String) -> Answer {
            switch (request.method, route) {
            case ("POST", "/photo"):
                guard person.uploadsAvailable else { return notFound }
                guard let photo = filePart(named: "photo", in: request) else {
                    return refusal("photo", "The photo field is required.")
                }
                guard photo.count <= 5 * 1024 * 1024 else {
                    return Self.refusal("photo", "The photo field must not be greater than 5120 kilobytes.")
                }
                person.photo = photo
                person.updatedAt += 1
                return .json(200, Self.meJSON(person, base: base))
            case ("DELETE", "/photo"):
                person.photo = nil
                return .json(200, meJSON(person, base: base))
            default:
                let size = route.dropFirst("/photo/".count)
                guard let photo = person.photo, ["96", "192"].contains(size) else { return Self.notFound }
                return .data(200, photo, contentType: "image/webp")
            }
        }

        private static func base(of request: Request, before path: Substring) -> String {
            var components = URLComponents()
            components.scheme = request.url.scheme
            components.host = request.url.host()
            components.port = request.url.port
            return (components.string ?? "") + path
        }

        private static func changeName(_ body: Data, person: inout Person, base: String) -> Answer {
            let sent = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
            for key in ["first_name", "last_name"] {
                guard let value = sent[key] else { continue }
                let name = key.replacingOccurrences(of: "_", with: " ")
                guard let text = value as? String, !text.isEmpty else {
                    return refusal(key, "The \(name) field is required.")
                }
                guard text.count <= 255 else {
                    return refusal(key, "The \(name) field must not be greater than 255 characters.")
                }
            }
            if let first = sent["first_name"] as? String {
                person.firstName = first
            }
            if let last = sent["last_name"] as? String {
                person.lastName = last
            }
            person.updatedAt += 1
            return .json(200, meJSON(person, base: base))
        }

        private static func changeEmail(_ body: Data, person: inout Person, base: String) -> Answer {
            let sent = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
            if let refused = passwordRefusal(sent, person: person) {
                return refused
            }
            guard let email = sent["email"] as? String, email.contains("@"), email.count <= 255 else {
                return refusal("email", "The email field must be a valid email address.")
            }
            guard email == email.lowercased() else {
                return refusal("email", "The email field must be lowercase.")
            }
            guard !person.takenEmails.contains(email) else {
                return refusal("email", "The email has already been taken.")
            }
            person.email = email
            person.emailVerified = false
            person.updatedAt += 1
            return .json(200, meJSON(person, base: base))
        }

        private static func deleteAccount(_ body: Data, person: inout Person) -> Answer {
            let sent = (try? JSONSerialization.jsonObject(with: body) as? [String: Any]) ?? [:]
            if let refused = passwordRefusal(sent, person: person) {
                return refused
            }
            person.isDeleted = true
            return .json(204, "")
        }

        /// The instance's check of the current password, before anything else.
        private static func passwordRefusal(_ sent: [String: Any], person: Person) -> Answer? {
            guard let password = person.password else {
                return refusal(
                    "password",
                    "Your account has no password. Do this from Monica on the web, where you can confirm it is you with a passkey."
                )
            }
            guard let typed = sent["password"] as? String, !typed.isEmpty else {
                return refusal("password", "The password field is required.")
            }
            guard typed == password else {
                return refusal("password", "That is not the right password.")
            }
            return nil
        }

        static func refusal(_ field: String, _ message: String) -> Answer {
            .json(422, #"{"message":\#(text(message)),"errors":{"\#(field)":[\#(text(message))]}}"#)
        }

        /// The bytes of the file part `name` of a multipart body.
        private static func filePart(named name: String, in request: Request) -> Data? {
            guard let type = request.headers["Content-Type"], let range = type.range(of: "boundary=") else { return nil }
            let boundary = Data("--\(type[range.upperBound...])".utf8)
            let header = Data("name=\"\(name)\"".utf8)
            let body = request.body
            guard let headerRange = body.range(of: header),
                  let start = body.range(of: Data("\r\n\r\n".utf8), in: headerRange.upperBound ..< body.endIndex)?.upperBound,
                  let end = body.range(of: boundary, in: start ..< body.endIndex)?.lowerBound,
                  end >= start + 2
            else { return nil }
            return body.subdata(in: start ..< end - 2)
        }
    }
#endif
