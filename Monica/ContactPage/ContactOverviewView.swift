// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The Overview tab: Reminders, Immediate family, Groups and Timeline, each from its own part, each
/// loading, failing or going stale on its own. Stateless. See
/// `specs/009-contact-view/contracts/ui.md`.
struct ContactOverviewView: View {
    let state: ContactUiState
    let contactName: String
    let today: Day
    let onFilter: (ReminderFilter) -> Void
    let onRetry: (ContactPart) -> Void
    let onOpenContact: (String) -> Void
    /// "See the whole timeline".
    var onOpenTimeline: () -> Void = {}

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            reminders
            family
            groups
            timeline
        }
    }

    // MARK: Reminders

    @ViewBuilder
    private var reminders: some View {
        BlockHeading(title: "contact_reminders", action: "contact_add", actionLabel: "contact_add_reminder")
        switch state.reminders {
        case let .loaded(reminders, _):
            if reminders.dates.isEmpty {
                ContactCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: String(format: localizedText("contact_no_reminders", locale: locale), locale: locale, contactName))
                            .font(.body)
                            .foregroundStyle(Color.ink)
                        Text("contact_no_reminders_line")
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                }
            } else {
                Picker(selection: Binding(get: { state.reminderFilter }, set: { onFilter($0) })) {
                    ForEach(ReminderFilter.allCases, id: \.self) { filter in
                        Text(filter.title).tag(filter)
                    }
                } label: {
                    Text("contact_reminders")
                }
                .pickerStyle(.segmented)
                let dates = reminders.dates(in: state.reminderFilter)
                if dates.isEmpty {
                    EmptyBlockText(text: localizedText(state.reminderFilter.emptyKey, locale: locale))
                } else {
                    ContactCard {
                        ForEach(Array(dates.enumerated()), id: \.element.id) { index, date in
                            ReminderRowView(date: date, today: today, isFirst: index == 0)
                        }
                    }
                }
            }
        case let .failed(error):
            PartPlaceholder(error: error, name: "contact_reminders") { onRetry(.reminders) }
        default:
            PartPlaceholder(error: nil, name: "contact_reminders") {}
        }
    }

    // MARK: Immediate family

    @ViewBuilder
    private var family: some View {
        BlockHeading(title: "contact_immediate_family", action: "contact_add", actionLabel: "contact_add_family")
        switch state.relationships {
        case let .loaded(relationships, _):
            let family = relationships.immediateFamily
            if family.isEmpty {
                EmptyBlockText(text: localizedText("contact_no_family", locale: locale))
            } else {
                familyGroup("contact_parents", family.parents)
                familyGroup("contact_children", family.children)
                familyGroup("contact_current_partner", family.partners)
            }
        case let .failed(error):
            PartPlaceholder(error: error, name: "contact_immediate_family") { onRetry(.relationships) }
        default:
            PartPlaceholder(error: nil, name: "contact_immediate_family") {}
        }
    }

    @ViewBuilder
    private func familyGroup(_ caption: LocalizedStringResource, _ people: [Related]) -> some View {
        if !people.isEmpty {
            Text(caption)
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Color.groupedMuted)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.top, 4)
            ContactCard {
                ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                    RelatedRowView(
                        person: person,
                        face: state.face(of: person),
                        photo: state.face(of: person).avatarURL.flatMap { state.avatars[$0] },
                        detail: nil,
                        isFirst: index == 0,
                        onOpen: onOpenContact
                    )
                }
            }
        }
    }

    // MARK: Groups

    @ViewBuilder
    private var groups: some View {
        switch state.groups {
        case .unavailable:
            EmptyView()
        case let .loaded(groups, _):
            BlockHeading(title: "contact_groups", action: "contact_add", actionLabel: "contact_add_to_group")
            if groups.memberships.isEmpty {
                EmptyBlockText(text: localizedText("contact_no_groups", locale: locale))
            } else {
                ContactCard {
                    ForEach(Array(groups.memberships.enumerated()), id: \.element.id) { index, membership in
                        MembershipRowView(membership: membership, isFirst: index == 0)
                    }
                }
            }
        case let .failed(error):
            BlockHeading(title: "contact_groups", action: "contact_add", actionLabel: "contact_add_to_group")
            PartPlaceholder(error: error, name: "contact_groups") { onRetry(.groups) }
        case .loading, .notFound:
            BlockHeading(title: "contact_groups", action: "contact_add", actionLabel: "contact_add_to_group")
            PartPlaceholder(error: nil, name: "contact_groups") {}
        }
    }

    // MARK: Timeline

    @ViewBuilder
    private var timeline: some View {
        BlockHeading(title: "contact_timeline", action: "contact_add_life_event")
        switch state.timeline {
        case let .loaded(timeline, _):
            if timeline.events.isEmpty {
                EmptyBlockText(text: localizedText("contact_no_timeline", locale: locale))
            } else {
                ForEach(timeline.byYear, id: \.year) { year in
                    Text(verbatim: timelineYearCaption(year.year, count: year.events.count, locale: locale))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.groupedMuted)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                    ContactCard {
                        ForEach(Array(year.events.enumerated()), id: \.element.id) { index, event in
                            TimelineRowView(event: event, isFirst: index == 0)
                        }
                    }
                }
                if timeline.hasMore {
                    Button(action: onOpenTimeline) {
                        Text("contact_see_whole_timeline")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OutlinedButtonStyle())
                }
            }
        case let .failed(error):
            PartPlaceholder(error: error, name: "contact_timeline") { onRetry(.timeline) }
        default:
            PartPlaceholder(error: nil, name: "contact_timeline") {}
        }
    }
}

extension ReminderFilter {
    var title: LocalizedStringResource {
        switch self {
        case .all: "contact_filter_all"
        case .overdue: "contact_filter_overdue"
        case .today: "contact_filter_today"
        case .upcoming: "contact_filter_upcoming"
        }
    }

    /// The web's line for a segment with nothing in it.
    var emptyKey: String {
        switch self {
        case .all, .upcoming: "contact_nothing_upcoming"
        case .overdue: "contact_nothing_overdue"
        case .today: "contact_nothing_today"
        }
    }
}
