// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// How long ago `date` was, in the person's language: "3 hours ago", "yesterday", "il y a 3 jours".
/// Under a minute ago, or in the future (a phone clock behind the instance's), it is "now". Used by
/// the "not up to date" line and by a vault's opened line, so both say time the same way.
func relativeTime(_ date: Date, now: Date, locale: Locale) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = locale
    formatter.unitsStyle = .full
    formatter.dateTimeStyle = .named
    let shown = now.timeIntervalSince(date) < 60 ? now : date
    return formatter.localizedString(for: shown, relativeTo: now)
}

/// The app's texts in `locale`'s language, English when the app does not speak it: for a text built
/// outside a view, such as an announcement or a spoken label, in the language the screen shows.
func localizedBundle(for locale: Locale) -> Bundle {
    for language in [locale.language.languageCode?.identifier, "en"].compactMap(\.self) {
        if let path = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: path) {
            return bundle
        }
    }
    return .main
}

/// A text of the app in `locale`'s language.
func localizedText(_ key: String, locale: Locale) -> String {
    localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
}

/// How far `day` is from `today`, in days, weeks, months or years, in the person's language:
/// "Today", "Yesterday", "In 8 days", "3 days ago", "2 weeks ago". Days are counted as calendar
/// days, so a day is never "23 hours ago". Written to stand alone, as on a row of the dashboard.
func relativeDay(_ day: Day, today: Day, locale: Locale) -> String {
    let days = today.days(to: day)
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = locale
    formatter.unitsStyle = .full
    formatter.dateTimeStyle = .named
    formatter.formattingContext = .beginningOfSentence
    // What is coming is said in days for a month, as reminders count down; what is past rounds to
    // weeks after a week, as the web's timeline does.
    let components = switch abs(days) {
    case ..<7: DateComponents(day: days)
    case ..<30 where days > 0: DateComponents(day: days)
    case ..<30: DateComponents(weekOfMonth: days / 7)
    case ..<365: DateComponents(month: days / 30)
    default: DateComponents(year: days / 365)
    }
    return formatter.localizedString(from: components)
}

/// When a life event happened, as precisely as it is known: relative for a day, "March 2024" for a
/// month, the year for a year or a decade, nothing when unknown.
func lifeEventWhen(_ day: Day, precision: DatePrecision, today: Day, locale: Locale) -> String {
    guard let date = day.date else { return "" }
    var style = Date.FormatStyle(locale: locale, calendar: Day.calendar, timeZone: Day.calendar.timeZone)
    switch precision {
    case .day:
        return relativeDay(day, today: today, locale: locale)
    case .month:
        style = style.month(.wide).year()
        return date.formatted(style)
    case .year, .decade:
        return date.formatted(style.year())
    case .unknown:
        return ""
    }
}

/// How long ago `day` was, in its shortest form, for the right side of a People row: "Today", "3d",
/// "2w", "1mo", "1y" ("Aujourd'hui", "3j", "2sem" in French), rounded as `relativeDay` rounds the
/// past. A day after today (a phone clock behind the instance's) is "Today".
func shortElapsed(_ day: Day, today: Day, locale: Locale) -> String {
    let days = day.days(to: today)
    guard days > 0 else {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.dateTimeStyle = .named
        formatter.formattingContext = .beginningOfSentence
        return formatter.localizedString(from: DateComponents(day: 0))
    }
    let formatter = DateComponentsFormatter()
    formatter.unitsStyle = .abbreviated
    formatter.maximumUnitCount = 1
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    formatter.calendar = calendar
    let components = switch days {
    case ..<7: DateComponents(day: days)
    case ..<30: DateComponents(weekOfMonth: days / 7)
    case ..<365: DateComponents(month: days / 30)
    default: DateComponents(year: days / 365)
    }
    return formatter.string(from: components) ?? ""
}
