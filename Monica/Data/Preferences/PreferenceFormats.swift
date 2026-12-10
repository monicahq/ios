// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The examples, clocks and preview of the Preferences page, written as the web writes them
/// (`app/Enums/TimeFormatEnum.php`, `DateFormatEnum.php`, `NumberFormatEnum.php`,
/// `PreferencesViewModel.php`, `TimezonePanel.php`), with Foundation's formatters. Pure, so each one is
/// tested with fixed dates. See `specs/018-account-preferences/research.md`, R5 and R8.
enum PreferenceFormats {
    /// The most results the time zone search shows, as on the web.
    static let resultLimit = 8

    /// What the preview line says, before it is put in its sentence.
    struct Preview: Equatable {
        let time: String
        let date: String
        let language: String
    }

    // MARK: Writing

    /// A time of day in `zone`: `14:00`, or `2:00 PM` with AM and PM never translated, as on the web.
    static func time(_ date: Date, format: TimeFormat, in zone: TimeZone) -> String {
        formatter(format == .twentyFour ? "HH:mm" : "h:mm a", locale: posix, zone: zone).string(from: date)
    }

    /// A date in `zone`. Only the spelled-out month is written in the account's language; the other
    /// formats are digits and separators.
    static func date(_ date: Date, format: DateFormat, language: String, in zone: TimeZone) -> String {
        let (pattern, locale): (String, Locale) = switch format {
        case .dayFirst: ("dd/MM/yyyy", posix)
        case .monthFirst: ("MM/dd/yyyy", posix)
        case .yearFirst: ("yyyy-MM-dd", posix)
        case .monthSpelled: ("d MMMM yyyy", Locale(identifier: language))
        }
        return formatter(pattern, locale: locale, zone: zone).string(from: date)
    }

    /// A number with two decimals and the format's separators: `1,234.56`, `1.234,56`, `1 234,56`
    /// (with a no-break space) or `1234.56`.
    static func number(_ value: Double, format: NumberFormat) -> String {
        let formatter = NumberFormatter()
        formatter.locale = posix
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.groupingSize = 3
        formatter.usesGroupingSeparator = format != .noSeparator
        switch format {
        case .commaDot, .noSeparator:
            formatter.groupingSeparator = ","
            formatter.decimalSeparator = "."
        case .dotComma:
            formatter.groupingSeparator = "."
            formatter.decimalSeparator = ","
        case .spaceComma:
            formatter.groupingSeparator = "\u{00A0}"
            formatter.decimalSeparator = ","
        }
        return formatter.string(from: value as NSNumber) ?? ""
    }

    // MARK: Examples

    /// 14:00 written in `format`.
    static func timeExample(_ format: TimeFormat) -> String {
        time(Date(timeIntervalSince1970: 14 * 3600), format: format, in: utc)
    }

    /// The 21st of the current month in `zone`, written in `format`, as on the web.
    static func dateExample(_ format: DateFormat, language: String, now: Date, in zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var parts = calendar.dateComponents([.year, .month, .hour, .minute], from: now)
        parts.day = 21
        let twentyFirst = calendar.date(from: parts) ?? now
        return date(twentyFirst, format: format, language: language, in: zone)
    }

    /// 1234.56 written in `format`.
    static func numberExample(_ format: NumberFormat) -> String {
        number(1234.56, format: format)
    }

    // MARK: Time zones

    /// The zone's distance from UTC at `date`, as PHP's `P`: `+01:00`, `-03:30`, `+00:00`. Nil for a
    /// zone the phone does not know.
    static func offset(of zone: String, at date: Date) -> String? {
        guard let seconds = TimeZone(identifier: zone)?.secondsFromGMT(for: date) else { return nil }
        let minutes = abs(seconds) / 60
        return String(format: "%@%02d:%02d", seconds < 0 ? "-" : "+", minutes / 60, minutes % 60)
    }

    /// The time it is in the zone at `date`; nil for a zone the phone does not know.
    static func clock(of zone: String, format: TimeFormat, at date: Date) -> String? {
        TimeZone(identifier: zone).map { time(date, format: format, in: $0) }
    }

    /// The zones the query reaches, as the web's search: the lowercased query found in the city, the
    /// country or the zone; none for an empty query; at most `resultLimit`.
    static func search(_ zones: [TimeZoneEntry], query: String) -> [TimeZoneEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return [] }
        return Array(zones.lazy.filter { $0.searchText.contains(needle) }.prefix(resultLimit))
    }

    // MARK: The preview

    /// "It is :time on :date where you are, in :language.", for `date` in the person's zone. `language`
    /// is the current language's description; without one the code stands in.
    static func preview(_ preferences: AccountPreferences, language: Language?, at date: Date) -> Preview {
        let zone = TimeZone(identifier: preferences.timezone) ?? utc
        let code = language?.code ?? preferences.locale ?? "en"
        let dateFormat = preferences.dateFormat ?? language?.dateFormat ?? .dayFirst
        return Preview(
            time: time(date, format: preferences.timeFormat, in: zone),
            date: self.date(date, format: dateFormat, language: code, in: zone),
            language: language?.label ?? preferences.locale ?? ""
        )
    }

    // MARK: Private

    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let utc = TimeZone(secondsFromGMT: 0) ?? .current

    private static func formatter(_ pattern: String, locale: Locale, zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.dateFormat = pattern
        return formatter
    }
}
