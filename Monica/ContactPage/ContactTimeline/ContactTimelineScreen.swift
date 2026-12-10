// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `ContactTimelineScreen` to its `ContactTimelineViewModel`.
struct ContactTimelineRoute: View {
    @State var viewModel: ContactTimelineViewModel
    let onBack: () -> Void
    /// A tab of the vault's tab bar, chosen on the screen.
    let onTab: (VaultTab) -> Void

    var body: some View {
        ContactTimelineScreen(
            state: viewModel.state,
            onBack: onBack,
            onTab: onTab,
            onTryAgain: { Task { await viewModel.load() } },
            onRefresh: { await viewModel.refresh() },
            onLoadMore: { await viewModel.loadMore() },
            onTryAgainMore: { Task { await viewModel.tryAgainMore() } },
            onAnnounced: { viewModel.announced() }
        )
        .task { await viewModel.load() }
    }
}

/// A contact's whole timeline: Upcoming, then the past by year, each heading with its full count,
/// the next page asked when the end of the list shows. Stateless. See
/// `specs/015-contact-timeline/contracts/ui.md`.
struct ContactTimelineScreen: View {
    let state: ContactTimelineUiState
    var onBack: () -> Void = {}
    var onTab: (VaultTab) -> Void = { _ in }
    var onTryAgain: () -> Void = {}
    var onRefresh: () async -> Void = {}
    var onLoadMore: () async -> Void = {}
    var onTryAgainMore: () -> Void = {}
    var onAnnounced: () -> Void = {}

    @Environment(\.locale) private var locale
    /// Where VoiceOver goes when a page arrives or fails.
    @AccessibilityFocusState private var focus: TimelineFocus?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                switch state.timeline {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 48)
                        .accessibilityLabel(Text("timeline_loading"))
                case .notFound:
                    message(String(localized: "contact_not_found"), button: "contact_go_back", action: onBack)
                case let .failed(error):
                    message(String(localized: error.message), button: "contact_try_again", action: onTryAgain)
                case .unavailable:
                    EmptyView()
                case let .loaded(timeline, staleSince):
                    StaleNoticeView(since: staleSince)
                        .padding(.horizontal, 4)
                    if timeline.isEmpty {
                        empty
                    } else {
                        sections(timeline)
                        footer(timeline)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .refreshable { await onRefresh() }
        .background(Color.groupedPage)
        .navigationTitle(Text("contact_timeline"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                title
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VaultTabBarView(selection: .people, onSelect: onTab)
        }
        .onChange(of: state.arrived) { _, arrived in
            guard let arrived else { return }
            announce(timelineArrivedAnnouncement(arrived, locale: locale))
            // On the first new row, so swiping on reads them in order.
            focus = state.arrivedFirstID.map(TimelineFocus.row)
            onAnnounced()
        }
        .onChange(of: state.footer) { _, footer in
            if case let .failed(error) = footer {
                announce("\(localizedText("timeline_more_failed", locale: locale)) \(String(localized: error.message))")
                focus = .tryAgain
            }
        }
        .onChange(of: state.timeline) { _, timeline in
            switch timeline {
            case .notFound: AccessibilityNotification.Announcement(String(localized: "contact_not_found")).post()
            case let .failed(error): AccessibilityNotification.Announcement(String(localized: error.message)).post()
            default: break
            }
        }
        .onChange(of: state.timeline.staleSince == nil) {
            // Only between a copy and the instance's answer: "not found" and loading are not "up to date".
            guard case .loaded = state.timeline else { return }
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.timeline.staleSince, now: .now, locale: locale)).post()
        }
    }

    /// Said over what VoiceOver is reading, often the footer just reached.
    private func announce(_ text: String) {
        var announcement = AttributedString(text)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// "Timeline" with the contact's name below it, read as one header.
    private var title: some View {
        VStack(spacing: 0) {
            Text("contact_timeline")
                .font(.headline)
                .foregroundStyle(Color.ink)
            if let name = state.name {
                Text(verbatim: name)
                    .font(.caption)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
        // The bar does not grow: capped as the system caps bar titles, shown whole by the Large
        // Content Viewer.
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityShowsLargeContentViewer {
            Text(verbatim: [String(localized: "contact_timeline"), state.name].compactMap(\.self).joined(separator: "\n"))
        }
    }

    private func sections(_ timeline: WholeTimeline) -> some View {
        ForEach(timeline.sections) { section in
            Text(verbatim: caption(section))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.top, 4)
            ContactCard {
                ForEach(Array(section.events.enumerated()), id: \.element.id) { index, event in
                    TimelineRowView(event: event, isFirst: index == 0, showsYear: section.kind == .upcoming)
                        .accessibilityFocused($focus, equals: .row(event.id))
                }
            }
        }
    }

    private func caption(_ section: TimelineSection) -> String {
        switch section.kind {
        case .upcoming: timelineUpcomingCaption(count: section.count, locale: locale)
        case let .year(year): timelineYearCaption(year, count: section.count, locale: locale)
        }
    }

    @ViewBuilder
    private func footer(_ timeline: WholeTimeline) -> some View {
        switch state.footer {
        case .none:
            EmptyView()
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 60)
                .accessibilityLabel(Text("timeline_loading"))
                // Shows when the end of the list is reached; again for each new page to ask.
                .task(id: timeline.next) { await onLoadMore() }
        case let .failed(error):
            VStack(alignment: .leading, spacing: 8) {
                Text("timeline_more_failed")
                    .foregroundStyle(Color.ink)
                Text(error.message)
                    .foregroundStyle(Color.groupedMuted)
                Button("contact_try_again", action: onTryAgainMore)
                    .buttonStyle(TextButtonStyle())
                    .accessibilityFocused($focus, equals: .tryAgain)
                    .padding(.leading, -12)
            }
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
    }

    /// The web's empty timeline, named after the contact when their name is known.
    private var empty: some View {
        ContactCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: timelineEmptyTitle(name: state.name, locale: locale))
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                if let line = timelineEmptyLine(name: state.name, locale: locale) {
                    Text(verbatim: line)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
        }
    }

    private func message(_ text: String, button: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        VStack(spacing: 20) {
            Text(verbatim: text)
                .font(.body)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(String(localized: button), action: action)
                .buttonStyle(OutlinedButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }
}

/// What takes VoiceOver's focus on the whole timeline.
private enum TimelineFocus: Hashable {
    /// The first row a page added.
    case row(String)
    /// "Try again", after the next page failed.
    case tryAgain
}
