// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// A reminder date: its name, "Overdue" in words, when and how often, then the two answers,
/// inactive until answering exists in the app. Stateless.
struct ReminderRowView: View {
    let date: ReminderDate
    let today: Day
    let isFirst: Bool

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: date.name)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    if date.category == .overdue {
                        Text("contact_overdue")
                            .font(.caption.weight(.semibold))
                            // The vault colours' measured pair: 4.5:1 in light and dark.
                            .foregroundStyle(VaultColour.rust.initialColour)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(VaultColour.rust.tint, in: Capsule())
                    }
                }
                Text(verbatim: reminderLine(date, today: today, locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                answer("contact_i_remembered", label: "contact_i_remembered_for")
                answer("contact_i_forgot", label: "contact_i_forgot_for")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.trailing, 16)
        .overlay(alignment: .top) {
            if !isFirst {
                Rectangle().fill(Color.hairline).frame(height: 0.5)
            }
        }
        .padding(.leading, 16)
    }

    private func answer(_ text: LocalizedStringResource, label: String) -> some View {
        Button {} label: {
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.groupedMuted)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .overlay(Capsule().strokeBorder(Color.hairlineStrong, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // Inactive until answering a reminder exists in the app.
        .disabled(true)
        .accessibilityLabel(Text(verbatim: String(format: localizedText(label, locale: locale), locale: locale, date.name)))
    }
}

/// Somebody linked to the contact: photo or initials, name and role. A contact of the vault opens their page;
/// somebody named only is read as text. Stateless.
struct RelatedRowView: View {
    let person: Related
    /// Their face and photo, once loaded; initials without a photo.
    let face: Face
    let photo: Data?
    /// A second line: the role, "Ended"...
    let detail: String?
    let isFirst: Bool
    let onOpen: (String) -> Void

    var body: some View {
        if person.isPartial {
            content(showsChevron: false)
                .accessibilityElement(children: .combine)
        } else {
            Button {
                onOpen(person.id)
            } label: {
                content(showsChevron: true)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("contact_opens_page"))
        }
    }

    private func content(showsChevron: Bool) -> some View {
        HStack(spacing: 12) {
            FaceView(face: face, photo: photo)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: person.name)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    if let detail, !detail.isEmpty {
                        Text(verbatim: detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.groupedMuted)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 10)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .overlay(alignment: .top) {
                if !isFirst {
                    Rectangle().fill(Color.hairline).frame(height: 0.5)
                }
            }
        }
        .padding(.leading, 16)
        .contentShape(Rectangle())
    }
}

/// A group the contact belongs or belonged to, with its dates and "Left" for a past one. Stateless.
struct MembershipRowView: View {
    let membership: Membership
    let isFirst: Bool

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: membership.groupName)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                if let dates = membershipDates(membership, locale: locale) {
                    Text(verbatim: dates)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if !membership.isCurrent {
                Text("contact_left")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.hairline, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.trailing, 16)
        .overlay(alignment: .top) {
            if !isFirst {
                Rectangle().fill(Color.hairline).frame(height: 0.5)
            }
        }
        .padding(.leading, 16)
        .accessibilityElement(children: .combine)
    }
}

/// A life event of the Timeline: its title and day, then where, what was written and who was there.
/// Stateless.
struct TimelineRowView: View {
    let event: TimelineEvent
    let isFirst: Bool
    /// Under a caption without a year (the whole timeline's Upcoming), the day carries its year.
    var showsYear = false

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "calendar")
                .font(.subheadline)
                .foregroundStyle(VaultColour.blue.initialColour)
                .frame(width: 36, height: 36)
                .background(VaultColour.blue.tint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                // The day under the title at accessibility sizes, so neither is squeezed.
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                layout {
                    Text(verbatim: event.title)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                    }
                    if let day = timelineDay(event.day, precision: event.precision, locale: locale, showsYear: showsYear) {
                        Text(verbatim: day)
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                            // "September 8" rather than "9/8".
                            .accessibilityLabel(Text(verbatim: timelineSpokenDay(
                                event.day, precision: event.precision, locale: locale, showsYear: showsYear
                            ) ?? day))
                    }
                }
                ForEach([event.place, event.note, withPeople(event.others, locale: locale)].compactMap(\.self), id: \.self) { line in
                    Text(verbatim: line)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 10)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                if !isFirst {
                    Rectangle().fill(Color.hairline).frame(height: 0.5)
                }
            }
        }
        .padding(.leading, 16)
        .padding(.top, 2)
        .accessibilityElement(children: .combine)
    }
}
