// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A list the instance answers a page at a time, newest first, as the account log and the emails
/// sent are. Rows that a new one pushed onto the next page are not shown twice; none can be missed,
/// since these records are never deleted. See `specs/019-account-logs/research.md`, R4.
struct PagedList<Item: Identifiable & Equatable>: Equatable where Item.ID: Hashable {
    private(set) var items: [Item] = []
    /// 0 before the first answer.
    private(set) var pagesLoaded = 0
    /// The instance's last `meta.total`.
    private(set) var total = 0
    /// The last page was short, or every row is shown.
    private(set) var isComplete = false

    /// The page to ask next; nil when there is none.
    var nextPage: Int? {
        isComplete ? nil : pagesLoaded + 1
    }

    /// The first page, in place of everything shown: a load or a refresh.
    func replacingFirst(page: [Item], total: Int, pageSize: Int) -> PagedList {
        var list = PagedList()
        return list.adding(page, total: total, pageSize: pageSize)
    }

    /// The next page, after the rows shown.
    func appending(page: [Item], total: Int, pageSize: Int) -> PagedList {
        var list = self
        return list.adding(page, total: total, pageSize: pageSize)
    }

    private mutating func adding(_ page: [Item], total: Int, pageSize: Int) -> PagedList {
        let known = Set(items.map(\.id))
        items += page.filter { !known.contains($0.id) }
        pagesLoaded += 1
        self.total = total
        isComplete = page.count < pageSize || items.count >= total
        return self
    }
}
