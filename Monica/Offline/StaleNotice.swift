// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The line a screen shows while what it displays comes from the offline copy: "Not up to date.
/// Last updated 3 hours ago." In words, so it never depends on colour, and in the person's
/// language, the relative time included.
func staleNoticeText(since: Date, now: Date, locale: Locale) -> String {
    let template = localizedBundle(for: locale).localizedString(forKey: "stale_notice", value: nil, table: nil)
    return String(format: template, locale: locale, relativeTime(since, now: now, locale: locale))
}

/// What VoiceOver says when the "not up to date" line appears (its text) or goes ("Up to date."),
/// after `prefix` when something else must be said at the same moment, since a second announcement
/// would cut the first one off.
func staleAnnouncement(since: Date?, prefix: String? = nil, now: Date, locale: Locale) -> String {
    let stale = since.map { staleNoticeText(since: $0, now: now, locale: locale) }
        ?? localizedBundle(for: locale).localizedString(forKey: "stale_notice_gone", value: nil, table: nil)
    return [prefix, stale].compactMap(\.self).joined(separator: " ")
}
