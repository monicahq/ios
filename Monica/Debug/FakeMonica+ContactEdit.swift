// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

#if DEBUG
    import Foundation

    /// What the fake Monica answers to the edit screen: changing a name and deleting a contact, as
    /// `resources/docs/api/06-contacts.php` describes them. Each change is written into the
    /// contact's sheet and the vault's people, so the page and the lists read it afterwards. See
    /// `specs/014-contact-edit/contracts/monica-api.md`.
    extension FakeMonica {
        /// The longest each part of a name may be (`ContactNameController`).
        private static let nameLimits = [
            "prefix": 50, "first_name": 255, "middle_name": 255, "last_name": 255, "suffix": 50,
            "maiden_name": 255, "nickname": 255,
        ]

        /// An edit route of a contact, answered here; nil for any other route. `route` is what follows
        /// `/api/v1/vaults`.
        func contactEdit(_ request: Request, route: String) -> Answer? {
            let parts = route.split(separator: "/").map(String.init)
            let asked: ContactRoute
            if request.method == "PUT", parts.count == 4, parts[1] == "contacts", parts[3] == "name" {
                asked = .name
            } else if request.method == "DELETE", parts.count == 3, parts[1] == "contacts" {
                asked = .delete
            } else {
                return nil
            }
            guard request.headers["Authorization"]?.hasPrefix("Bearer ") == true else {
                return .json(401, #"{"message":"Unauthenticated."}"#)
            }
            let (vault, contact) = (parts[0], parts[2])
            return state.withLock { state in
                guard state.settings.vaults.contains(where: { $0.id == vault }), !state.settings.goneVaultIDs.contains(vault),
                      let sheet = state.settings.contactSheets[contact]
                else { return Self.notFound }
                if state.settings.failingContactRoutes.contains(asked) {
                    return .failure(.notConnectedToInternet)
                }
                switch asked {
                case .name:
                    return Self.changeName(request.body, sheet: sheet, vault: vault, contact: contact, settings: &state.settings)
                default:
                    return Self.delete(sheet: sheet, vault: vault, contact: contact, settings: &state.settings)
                }
            }
        }

        /// `PUT …/name`: the parts sent change, a part sent as null is cleared, the others stay; the
        /// name shown and the display way of writing it follow.
        private static func changeName(
            _ body: Data, sheet: ContactSheet, vault: String, contact: String, settings: inout Settings
        ) -> Answer {
            guard let sent = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
                  var document = try? JSONSerialization.jsonObject(with: Data(sheet.contact.utf8)) as? [String: Any],
                  var attributes = document["attributes"] as? [String: Any]
            else { return .json(422, #"{"message":"The given data was invalid.","errors":{}}"#) }
            for (key, limit) in nameLimits {
                if let value = sent[key] as? String, value.count > limit {
                    let message = "The \(key.replacingOccurrences(of: "_", with: " ")) field must not be greater than \(limit) characters."
                    return .json(422, #"{"message":\#(text(message)),"errors":{"\#(key)":[\#(text(message))]}}"#)
                }
            }
            for key in nameLimits.keys + ["name_order"] where sent.keys.contains(key) {
                let value = sent[key]
                attributes[key] = value is NSNull ? NSNull() : value
            }
            let shown = ["prefix", "first_name", "middle_name", "last_name", "suffix"]
                .compactMap { attributes[$0] as? String }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            attributes["name"] = shown.isEmpty ? "Unnamed contact" : shown
            if var representations = attributes["name_representations"] as? [[String: Any]],
               let index = representations.firstIndex(where: { $0["is_display"] as? Bool == true })
            {
                for (contactKey, representationKey) in [
                    ("prefix", "prefix"), ("first_name", "given_name"), ("middle_name", "additional_name"),
                    ("last_name", "family_name"), ("suffix", "suffix"), ("name_order", "name_order"),
                ] {
                    representations[index][representationKey] = attributes[contactKey] ?? NSNull()
                }
                attributes["name_representations"] = representations
            }
            document["attributes"] = attributes
            guard let data = try? JSONSerialization.data(withJSONObject: document, options: [.sortedKeys]),
                  let json = String(data: data, encoding: .utf8)
            else { return .json(500, #"{"message":"Server Error"}"#) }
            var sheet = sheet
            sheet.contact = json
            settings.contactSheets[contact] = sheet
            if let index = settings.dashboards[vault]?.contacts.firstIndex(where: { $0.id == contact }) {
                settings.dashboards[vault]?.contacts[index].name = attributes["name"] as? String ?? ""
                settings.dashboards[vault]?.contacts[index].nickname = attributes["nickname"] as? String
            }
            return .json(200, #"{"data":\#(json)}"#)
        }

        /// `DELETE …/contacts/{c}`: the contact leaves the vault; the contact representing the person
        /// stays.
        private static func delete(sheet: ContactSheet, vault: String, contact: String, settings: inout Settings) -> Answer {
            if sheet.contact.contains(#""is_me":true"#) {
                let message = "This is the contact that represents you, and it stays. "
                    + "Everything on the record is written from its point of view."
                return .json(422, #"{"message":\#(text(message)),"errors":{"contact":[\#(text(message))]}}"#)
            }
            settings.contactSheets[contact] = nil
            settings.dashboards[vault]?.contacts.removeAll { $0.id == contact }
            return .json(204, "")
        }
    }
#endif
