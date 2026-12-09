// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

// What the contact's page writes itself, in the person's language: values the instance writes (the
// template's fields) are shown as received. Pure, so each phrase is unit tested in English and
// French. See `specs/009-contact-view/research.md`, R11.

/// A text of the app with its arguments, in `locale`'s language.
private func text(_ value: String.LocalizationValue, locale: Locale) -> String {
    String(localized: value, bundle: localizedBundle(for: locale), locale: locale)
}

/// "58 years old · Basic contact", the age alone, the template alone, or nil with neither.
func contactSubtitle(_ contact: ContactSummary, locale: Locale) -> String? {
    let age = contact.age.map { text("contact_age \($0)", locale: locale) }
    let template = contact.templateName.flatMap { $0.isEmpty ? nil : $0 }
    switch (age, template) {
    case let (age?, template?):
        return String(format: localizedText("contact_subtitle", locale: locale), locale: locale, age, template)
    case let (age?, nil):
        return age
    case let (nil, template?):
        return template
    case (nil, nil):
        return nil
    }
}

/// How often a reminder comes back, as the web says it: "Once", "Monthly", "Every 3 months".
func repeatPhrase(_ repeat: ReminderDate.Repeat, locale: Locale) -> String {
    switch (`repeat`.cadence, `repeat`.interval) {
    case (.once, _): localizedText("contact_once", locale: locale)
    case (.weekly, 1): localizedText("contact_weekly", locale: locale)
    case (.monthly, 1): localizedText("contact_monthly", locale: locale)
    case (.yearly, 1): localizedText("contact_yearly", locale: locale)
    case let (.weekly, interval): text("contact_every_week \(interval)", locale: locale)
    case let (.monthly, interval): text("contact_every_month \(interval)", locale: locale)
    case let (.yearly, interval): text("contact_every_year \(interval)", locale: locale)
    }
}

/// A day written in full numbers, in the person's order: "12/1/2026", "01/12/2026".
func numericDay(_ day: Day, locale: Locale) -> String {
    guard let date = day.date else { return "" }
    let style = Date.FormatStyle(date: .numeric, time: .omitted, locale: locale, calendar: Day.calendar, timeZone: Day.calendar.timeZone)
    return date.formatted(style)
}

/// When a reminder date falls: "12/1/2026 · Yesterday".
func reminderWhen(_ day: Day, today: Day, locale: Locale) -> String {
    String(
        format: localizedText("contact_reminder_when", locale: locale), locale: locale,
        numericDay(day, locale: locale), relativeDay(day, today: today, locale: locale)
    )
}

/// The line of a reminder date: when, then how often, when known.
func reminderLine(_ date: ReminderDate, today: Day, locale: Locale) -> String {
    let when = reminderWhen(date.day, today: today, locale: locale)
    guard let `repeat` = date.repeat else { return when }
    return String(
        format: localizedText("contact_reminder_when", locale: locale),
        locale: locale,
        when,
        repeatPhrase(`repeat`, locale: locale)
    )
}

/// The dates of a membership: "Since Sep 22, 1994", "Mar 1, 2002 to Jan 15, 2003", "Until Jan 15,
/// 2003", or nil without any.
func membershipDates(_ membership: Membership, locale: Locale) -> String? {
    let joined = membership.joinedOn.map { mediumDay($0, locale: locale) }
    let left = membership.leftOn.map { mediumDay($0, locale: locale) }
    return switch (joined, left) {
    case let (joined?, left?): String(format: localizedText("contact_between", locale: locale), locale: locale, joined, left)
    case let (joined?, nil): String(format: localizedText("contact_since", locale: locale), locale: locale, joined)
    case let (nil, left?): String(format: localizedText("contact_until", locale: locale), locale: locale, left)
    case (nil, nil): nil
    }
}

/// A day with its month in short words: "Sep 22, 1994", "22 sept. 1994".
func mediumDay(_ day: Day, locale: Locale) -> String {
    guard let date = day.date else { return "" }
    return date.formatted(Date.FormatStyle(
        date: .abbreviated,
        time: .omitted,
        locale: locale,
        calendar: Day.calendar,
        timeZone: Day.calendar.timeZone
    ))
}

/// The caption of a year of the Timeline: "2009 · 2 entries"; without a year, the count alone.
func timelineYearCaption(_ year: Int?, count: Int, locale: Locale) -> String {
    let entries = text("contact_timeline_entries \(count)", locale: locale)
    guard let year else { return entries }
    return String(format: localizedText("contact_subtitle", locale: locale), locale: locale, String(year), entries)
}

/// The caption of the whole timeline's Upcoming section: "Upcoming · 2 entries".
func timelineUpcomingCaption(count: Int, locale: Locale) -> String {
    let entries = text("contact_timeline_entries \(count)", locale: locale)
    return String(
        format: localizedText("contact_subtitle", locale: locale),
        locale: locale,
        localizedText("timeline_upcoming", locale: locale),
        entries
    )
}

/// The day shown beside a life event of the Timeline, under its year's caption: "9/8" for a day,
/// the month for a month, nothing for less. With `showsYear`, under a caption without a year (the
/// whole timeline's Upcoming): "Mar 3, 2027", "March 2027", "2027".
func timelineDay(_ day: Day?, precision: DatePrecision, locale: Locale, showsYear: Bool = false) -> String? {
    guard let date = day?.date else { return nil }
    let style = Date.FormatStyle(locale: locale, calendar: Day.calendar, timeZone: Day.calendar.timeZone)
    if showsYear {
        return switch precision {
        case .day: date.formatted(style.year().month(.abbreviated).day())
        case .month: date.formatted(style.year().month(.wide))
        case .year: date.formatted(style.year())
        case .decade, .unknown: nil
        }
    }
    return switch precision {
    case .day: date.formatted(style.month(.defaultDigits).day())
    case .month: date.formatted(style.month(.wide))
    case .year, .decade, .unknown: nil
    }
}

/// "With Jack, Erica, Monica", or nil with nobody.
func withPeople(_ names: [String], locale: Locale) -> String? {
    guard !names.isEmpty else { return nil }
    let list = names.formatted(.list(type: .and).locale(locale))
    return String(format: localizedText("contact_with", locale: locale), locale: locale, list)
}

/// When the contact was last in touch, relative, or "never".
func lastInTouchText(_ date: Date?, now: Date, locale: Locale) -> String {
    guard let date else { return localizedText("contact_never", locale: locale) }
    return relativeTime(date, now: now, locale: locale)
}

/// The Reminders fact: "1 awaiting an answer" or "none waiting".
func awaitingText(_ count: Int, locale: Locale) -> String {
    count == 0 ? localizedText("contact_none_waiting", locale: locale) : text("contact_awaiting_answer \(count)", locale: locale)
}

/// The whole timeline's empty title: the web's, with the contact's name; without it, the page's.
func timelineEmptyTitle(name: String?, locale: Locale) -> String {
    guard let name else { return localizedText("contact_no_timeline", locale: locale) }
    return String(format: localizedText("timeline_empty_title", locale: locale), locale: locale, name)
}

/// The line under the empty title, with the contact's name; nil without it.
func timelineEmptyLine(name: String?, locale: Locale) -> String? {
    name.map { String(format: localizedText("timeline_empty_line", locale: locale), locale: locale, $0) }
}

/// What VoiceOver says when a page of the whole timeline arrives: "30 more entries loaded".
func timelineArrivedAnnouncement(_ count: Int, locale: Locale) -> String {
    text("timeline_more_loaded \(count)", locale: locale)
}

/// The day of a life event as VoiceOver says it, the month written out: "September 8", or
/// "March 3, 2027" with `showsYear`; nil when no day is shown.
func timelineSpokenDay(_ day: Day?, precision: DatePrecision, locale: Locale, showsYear: Bool) -> String? {
    guard precision == .day, let date = day?.date else {
        return timelineDay(day, precision: precision, locale: locale, showsYear: showsYear)
    }
    let style = Date.FormatStyle(locale: locale, calendar: Day.calendar, timeZone: Day.calendar.timeZone)
    return showsYear ? date.formatted(style.year().month(.wide).day()) : date.formatted(style.month(.wide).day())
}
