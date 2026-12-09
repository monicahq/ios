// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A page of one of the API's lists: its rows, how many there are across every page, and which page
/// it is. A row that cannot be read is dropped rather than failing the whole page.
struct ApiPage<Item: Decodable>: Decodable {
    struct Meta: Decodable {
        let total: Int
        let page: Int?
    }

    let items: [Item]
    let total: Int
    /// The page returned, from 1; 1 when the instance does not say.
    let page: Int

    enum CodingKeys: String, CodingKey {
        case data, meta
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = try container.decode([Lossy<Item>].self, forKey: .data).compactMap(\.value)
        let meta = try container.decode(Meta.self, forKey: .meta)
        total = meta.total
        page = meta.page ?? 1
    }
}

/// A row that decodes to nil instead of throwing.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        value = try? Value(from: decoder)
    }
}

extension ApiPage: Sendable where Item: Sendable {}
