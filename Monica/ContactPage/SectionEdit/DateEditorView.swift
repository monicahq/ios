// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A date: the system's compact picker, or month and day when the year is unknown, then the
/// reminder that follows it when the field takes one. Stateless. See
/// `specs/016-contact-section-edit/research.md`, R4.
struct DateEditorView: View {
    let field: TemplateField
    let date: DateDraft
    /// The reminder the contact holds, to say that saving now removes it.
    let storedReminderIsOn: Bool
    let path: FieldPath
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let hint: Text
    let onChange: (DateDraft) -> Void

    @Environment(\.locale) private var locale

    /// Days are Gregorian on the instance, whatever calendar the phone shows.
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }

    /// A leap year, so 29 February can be kept when the year is unknown.
    private static let placeholderYear = 2000

    var body: some View {
        if let day = date.day {
            if date.yearUnknown {
                monthAndDay(day)
            } else {
                DatePicker(
                    selection: Binding(get: { date(of: day) }, set: { set(Day($0, calendar: calendar)) }),
                    displayedComponents: .date
                ) {
                    Text("section_edit_date")
                }
                .accessibilityLabel(Text(verbatim: "\(field.label), \(localizedText("section_edit_date", locale: locale))"))
                .accessibilityFocused(focus, equals: path)
                .accessibilityHint(hint)
            }
            if field.type == "recurring_date", field.offer?.yearMayBeUnknown == true {
                Toggle(isOn: Binding(get: { date.yearUnknown }, set: { unknown in
                    var date = date
                    date.yearUnknown = unknown
                    if !unknown, let day = date.day, day.year == Self.placeholderYear {
                        date.day = Day(year: Day(.now, calendar: calendar).year, month: day.month, day: min(day.day, 28))
                    }
                    onChange(date)
                })) {
                    Text("section_edit_year_unknown")
                }
            }
            Button("section_edit_clear_date", role: .destructive) {
                var date = date
                date.day = nil
                date.yearUnknown = false
                onChange(date)
            }
        } else {
            Button("section_edit_add_date") {
                var date = date
                date.day = Day(.now, calendar: calendar)
                onChange(date)
            }
            .accessibilityFocused(focus, equals: path)
            .accessibilityHint(hint)
        }
        if let reminder = date.reminder {
            reminderControls(reminder)
        }
    }

    private func date(of day: Day) -> Date {
        calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) ?? .now
    }

    // MARK: Without the year

    private func monthAndDay(_ day: Day) -> some View {
        Group {
            Picker(selection: Binding(get: { day.month }, set: { month in
                set(Day(year: Self.placeholderYear, month: month, day: min(day.day, Self.days(in: month))))
            })) {
                ForEach(1 ... 12, id: \.self) { month in
                    Text(verbatim: calendar.standaloneMonthSymbols[month - 1]).tag(month)
                }
            } label: {
                Text("section_edit_month")
            }
            .accessibilityFocused(focus, equals: path)
            .accessibilityHint(hint)
            Picker(selection: Binding(get: { day.day }, set: { set(Day(year: Self.placeholderYear, month: day.month, day: $0)) })) {
                ForEach(1 ... Self.days(in: day.month), id: \.self) { number in
                    Text(number, format: .number).tag(number)
                }
            } label: {
                Text("section_edit_day")
            }
        }
        .pickerStyle(.menu)
    }

    private func set(_ day: Day) {
        var date = date
        date.day = day
        onChange(date)
    }

    /// The days of `month` in a leap year.
    private static func days(in month: Int) -> Int {
        switch month {
        case 2: 29
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    // MARK: The reminder

    @ViewBuilder
    private func reminderControls(_ reminder: ReminderDraft) -> some View {
        Toggle(isOn: Binding(get: { reminder.isOn }, set: { isOn in setReminder { $0.isOn = isOn } })) {
            Text("section_edit_remind")
        }
        if reminder.isOn {
            Picker(selection: Binding(get: { reminder.cadence }, set: { cadence in setReminder { $0.cadence = cadence } })) {
                ForEach(ReminderRepeat.Cadence.allCases, id: \.self) { cadence in
                    Text(verbatim: cadenceText(cadence, locale: locale)).tag(cadence)
                }
            } label: {
                Text("section_edit_repeats")
            }
            .pickerStyle(.menu)
            if reminder.cadence != .once {
                Stepper(
                    value: Binding(get: { reminder.interval }, set: { interval in setReminder { $0.interval = interval } }),
                    in: 1 ... 99
                ) {
                    Text(verbatim: intervalText(reminder.cadence, interval: reminder.interval, locale: locale))
                }
            }
            DatePicker(
                selection: Binding(get: { time(of: reminder.time) }, set: { picked in setReminder { $0.time = timeText(picked) } }),
                displayedComponents: .hourAndMinute
            ) {
                Text("section_edit_at")
            }
            TextField(
                localizedText("section_edit_it_will_say", locale: locale),
                text: Binding(get: { reminder.name }, set: { name in setReminder { $0.name = name } })
            )
            .accessibilityLabel(Text("section_edit_it_will_say"))
        } else if storedReminderIsOn {
            Text("section_edit_reminder_removed")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func setReminder(_ edit: (inout ReminderDraft) -> Void) {
        var date = date
        guard var reminder = date.reminder else { return }
        edit(&reminder)
        date.reminder = reminder
        onChange(date)
    }

    /// "09:00" as a time of today.
    private func time(of text: String) -> Date {
        let parts = text.split(separator: ":").compactMap { Int($0) }
        let start = calendar.startOfDay(for: .now)
        guard parts.count >= 2 else { return start }
        return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: start) ?? start
    }

    private func timeText(_ date: Date) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
}
