// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

struct ContactPageTextTests {
    private let english = Locale(identifier: "en_US")
    private let french = Locale(identifier: "fr_FR")

    private func summary(age: Int?, template: String?) -> ContactSummary {
        ContactSummary(
            id: "c", name: "Chandler Bing", hasPhoto: false, isFavourite: false, isPartial: false, isArchived: false,
            isMe: false, age: age, templateName: template, lastInTouch: nil, updatedAt: nil
        )
    }

    // MARK: Subtitle

    @Test func `the subtitle joins the age and the template`() {
        #expect(contactSubtitle(summary(age: 58, template: "Basic contact"), locale: english) == "58 years old · Basic contact")
        #expect(contactSubtitle(summary(age: 58, template: "Contact de base"), locale: french) == "58 ans · Contact de base")
    }

    @Test func `the subtitle says one year in the singular`() {
        #expect(contactSubtitle(summary(age: 1, template: nil), locale: english) == "1 year old")
        #expect(contactSubtitle(summary(age: 1, template: nil), locale: french) == "1 an")
    }

    @Test func `the subtitle is the template alone without an age, and nothing without either`() {
        #expect(contactSubtitle(summary(age: nil, template: "Basic contact"), locale: english) == "Basic contact")
        #expect(contactSubtitle(summary(age: nil, template: ""), locale: english) == nil)
        #expect(contactSubtitle(summary(age: nil, template: nil), locale: english) == nil)
    }

    // MARK: Reminders

    @Test(arguments: [
        (ReminderDate.Repeat(cadence: .once, interval: 1), "Once", "Une fois"),
        (.init(cadence: .weekly, interval: 1), "Weekly", "Toutes les semaines"),
        (.init(cadence: .monthly, interval: 1), "Monthly", "Tous les mois"),
        (.init(cadence: .yearly, interval: 1), "Yearly", "Tous les ans"),
        (.init(cadence: .weekly, interval: 2), "Every 2 weeks", "Toutes les 2 semaines"),
        (.init(cadence: .monthly, interval: 3), "Every 3 months", "Tous les 3 mois"),
        (.init(cadence: .yearly, interval: 5), "Every 5 years", "Tous les 5 ans"),
    ])
    func `the repeat phrase says how often, as the web`(repeat: ReminderDate.Repeat, english: String, french: String) {
        #expect(repeatPhrase(`repeat`, locale: self.english) == english)
        #expect(repeatPhrase(`repeat`, locale: self.french) == french)
    }

    @Test func `a reminder line says the date, how far, and how often`() {
        let date = ReminderDate(
            id: "o", name: "Call", day: Day(year: 2026, month: 12, day: 1), category: .overdue,
            repeat: .init(cadence: .monthly, interval: 1)
        )
        let today = Day(year: 2026, month: 12, day: 2)

        #expect(reminderLine(date, today: today, locale: english) == "12/1/2026 · Yesterday · Monthly")
        #expect(reminderLine(date, today: today, locale: french) == "01/12/2026 · Hier · Tous les mois")
    }

    @Test func `a reminder line without a repeat stops at the day`() {
        let date = ReminderDate(id: "o", name: "Call", day: Day(year: 2026, month: 12, day: 2), category: .today, repeat: nil)

        #expect(reminderLine(date, today: Day(year: 2026, month: 12, day: 2), locale: english) == "12/2/2026 · Today")
    }

    @Test func `the reminders fact counts what waits, or says none waits`() {
        #expect(awaitingText(1, locale: english) == "1 awaiting an answer")
        #expect(awaitingText(0, locale: english) == "none waiting")
        #expect(awaitingText(2, locale: french) == "2 en attente de réponse")
    }

    @Test func `last in touch is relative, or never`() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)

        #expect(lastInTouchText(nil, now: now, locale: english) == "never")
        #expect(lastInTouchText(now.addingTimeInterval(-3 * 86400), now: now, locale: english) == "3 days ago")
    }

    // MARK: Groups

    private func membership(joined: Day?, left: Day?) -> Membership {
        Membership(id: "m", groupName: "G", joinedOn: joined, leftOn: left, isCurrent: left == nil)
    }

    @Test func `membership dates say since, between or until`() {
        let joined = Day(year: 1994, month: 9, day: 22)
        let left = Day(year: 2003, month: 1, day: 15)

        #expect(membershipDates(membership(joined: joined, left: nil), locale: english) == "Since Sep 22, 1994")
        #expect(membershipDates(membership(joined: joined, left: left), locale: english) == "Sep 22, 1994 to Jan 15, 2003")
        #expect(membershipDates(membership(joined: nil, left: left), locale: english) == "Until Jan 15, 2003")
        #expect(membershipDates(membership(joined: nil, left: nil), locale: english) == nil)
        #expect(membershipDates(membership(joined: joined, left: nil), locale: french) == "Depuis le 22 sept. 1994")
    }

    // MARK: Timeline

    private func event(_ id: String, _ day: Day?) -> TimelineEvent {
        TimelineEvent(id: id, title: id, day: day, precision: .day, place: nil, note: nil, others: [])
    }

    @Test func `the timeline groups events by year, newest first, those without a day last`() {
        let timeline = ContactTimeline(events: [
            event("a", Day(year: 2008, month: 5, day: 6)),
            event("b", nil),
            event("c", Day(year: 2009, month: 9, day: 8)),
            event("d", Day(year: 2008, month: 1, day: 15)),
        ], total: 4)

        let years = timeline.byYear

        #expect(years.map(\.year) == [2009, 2008, nil])
        #expect(years.map { $0.events.map(\.id) } == [["c"], ["a", "d"], ["b"]])
        #expect(timeline.hasMore == false)
        #expect(ContactTimeline(events: [event("a", nil)], total: 6).hasMore)
    }

    @Test func `upcoming life events alone are more to see`() {
        #expect(ContactTimeline(events: [event("a", nil)], total: 1, upcoming: 1).hasMore)
        #expect(ContactTimeline(events: [event("a", nil)], total: 1, upcoming: 0).hasMore == false)
    }

    @Test func `the upcoming caption counts its entries`() {
        #expect(timelineUpcomingCaption(count: 2, locale: english) == "Upcoming · 2 entries")
        #expect(timelineUpcomingCaption(count: 1, locale: french) == "À venir · 1 entrée")
    }

    @Test func `the empty whole timeline names the contact, as the web does`() {
        #expect(timelineEmptyTitle(name: "Chandler Bing", locale: english) == "Nothing on Chandler Bing’s timeline yet")
        #expect(timelineEmptyTitle(name: "Chandler Bing", locale: french) == "Rien dans la chronologie de Chandler Bing pour l’instant")
        #expect(timelineEmptyTitle(name: nil, locale: english) == "Nothing on the timeline yet")
        #expect(timelineEmptyLine(name: "Chandler Bing", locale: english) == """
        Life events, things you did together and changes to Chandler Bing’s relationships land here, newest first.
        """)
        #expect(timelineEmptyLine(name: nil, locale: english) == nil)
    }

    @Test func `VoiceOver hears the month of a life event's day written out`() {
        let day = Day(year: 2009, month: 9, day: 8)

        #expect(timelineSpokenDay(day, precision: .day, locale: english, showsYear: false) == "September 8")
        #expect(timelineSpokenDay(day, precision: .day, locale: english, showsYear: true) == "September 8, 2009")
        #expect(timelineSpokenDay(day, precision: .day, locale: french, showsYear: false) == "8 septembre")
        #expect(timelineSpokenDay(day, precision: .month, locale: english, showsYear: false) == "September")
        #expect(timelineSpokenDay(day, precision: .year, locale: english, showsYear: false) == nil)
    }

    @Test func `the arrival of a page is counted`() {
        #expect(timelineArrivedAnnouncement(30, locale: english) == "30 more entries loaded")
        #expect(timelineArrivedAnnouncement(1, locale: english) == "1 more entry loaded")
        #expect(timelineArrivedAnnouncement(15, locale: french) == "15 entrées de plus chargées")
    }

    @Test func `an upcoming life event's day carries its year`() {
        let day = Day(year: 2027, month: 3, day: 3)

        #expect(timelineDay(day, precision: .day, locale: english, showsYear: true) == "Mar 3, 2027")
        #expect(timelineDay(day, precision: .day, locale: french, showsYear: true) == "3 mars 2027")
        #expect(timelineDay(day, precision: .month, locale: english, showsYear: true) == "March 2027")
        #expect(timelineDay(day, precision: .year, locale: english, showsYear: true) == "2027")
        #expect(timelineDay(day, precision: .unknown, locale: english, showsYear: true) == nil)
    }

    @Test func `a year's caption counts its entries`() {
        #expect(timelineYearCaption(2009, count: 2, locale: english) == "2009 · 2 entries")
        #expect(timelineYearCaption(2009, count: 1, locale: french) == "2009 · 1 entrée")
        #expect(timelineYearCaption(nil, count: 3, locale: english) == "3 entries")
    }

    @Test func `a life event's day is as precise as known`() {
        let day = Day(year: 2009, month: 9, day: 8)

        #expect(timelineDay(day, precision: .day, locale: english) == "9/8")
        #expect(timelineDay(day, precision: .month, locale: english) == "September")
        #expect(timelineDay(day, precision: .year, locale: english) == nil)
        #expect(timelineDay(nil, precision: .day, locale: english) == nil)
    }

    @Test func `who was there is listed, or nothing`() {
        #expect(withPeople(["Jack", "Erica", "Monica"], locale: english) == "With Jack, Erica, and Monica")
        #expect(withPeople(["Jack", "Erica"], locale: french) == "Avec Jack et Erica")
        #expect(withPeople([], locale: english) == nil)
    }
}
