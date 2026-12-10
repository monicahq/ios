// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// A value read from the offline copy, and when the instance last answered it: what a screen shows
/// at once, and the date of its "not up to date" line if the instance cannot be reached.
struct Cached<Value: Equatable & Sendable>: Equatable, Sendable {
    let value: Value
    let updatedAt: Date
}
