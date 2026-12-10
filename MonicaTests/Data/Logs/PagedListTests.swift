// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A list loaded a page at a time, newest first, with no row shown twice.
struct PagedListTests {
    private struct Row: Identifiable, Equatable {
        let id: Int
    }

    private func rows(_ ids: ClosedRange<Int>) -> [Row] {
        ids.reversed().map(Row.init)
    }

    @Test func `the first page shows its rows and asks the second next`() {
        let list = PagedList<Row>().replacingFirst(page: rows(8 ... 10), total: 10, pageSize: 3)

        #expect(list.items.map(\.id) == [10, 9, 8])
        #expect(list.pagesLoaded == 1)
        #expect(list.total == 10)
        #expect(!list.isComplete)
        #expect(list.nextPage == 2)
    }

    @Test func `a row pushed onto the next page by a new one is not shown twice`() {
        let list = PagedList<Row>().replacingFirst(page: rows(8 ... 10), total: 10, pageSize: 3)
            // Row 11 arrived meanwhile: page 2 now starts with 8.
            .appending(page: rows(6 ... 8), total: 11, pageSize: 3)

        #expect(list.items.map(\.id) == [10, 9, 8, 7, 6])
        #expect(list.nextPage == 3)
    }

    @Test func `a whole page pushed down adds nothing and the next one carries on`() {
        let list = PagedList<Row>().replacingFirst(page: rows(8 ... 10), total: 10, pageSize: 3)
            .appending(page: rows(8 ... 10), total: 13, pageSize: 3)
            .appending(page: rows(5 ... 7), total: 13, pageSize: 3)

        #expect(list.items.map(\.id) == [10, 9, 8, 7, 6, 5])
        #expect(list.pagesLoaded == 3)
    }

    @Test func `a short page ends the list`() {
        let list = PagedList<Row>().replacingFirst(page: rows(3 ... 5), total: 99, pageSize: 3)
            .appending(page: rows(1 ... 2), total: 99, pageSize: 3)

        #expect(list.isComplete)
        #expect(list.nextPage == nil)
    }

    @Test func `reaching the total ends the list`() {
        let list = PagedList<Row>().replacingFirst(page: rows(1 ... 3), total: 3, pageSize: 3)

        #expect(list.isComplete)
        #expect(list.nextPage == nil)
    }

    @Test func `an empty first page is complete`() {
        let list = PagedList<Row>().replacingFirst(page: [], total: 0, pageSize: 50)

        #expect(list.items.isEmpty)
        #expect(list.isComplete)
    }

    @Test func `a refresh replaces everything shown`() {
        let list = PagedList<Row>().replacingFirst(page: rows(8 ... 10), total: 10, pageSize: 3)
            .appending(page: rows(5 ... 7), total: 10, pageSize: 3)
            .replacingFirst(page: rows(9 ... 11), total: 11, pageSize: 3)

        #expect(list.items.map(\.id) == [11, 10, 9])
        #expect(list.pagesLoaded == 1)
        #expect(list.nextPage == 2)
    }
}
