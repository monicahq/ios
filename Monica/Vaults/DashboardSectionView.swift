// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// One section of the dashboard as a card: a header that folds it, then its rows, its empty state,
/// its error or its "See all" link. Stateless. See `specs/006-vault-dashboard/contracts/ui.md`.
struct DashboardSectionView: View {
    let kind: DashboardSectionKind
    let section: SectionState
    let isFolded: Bool
    /// The face of a person row, with its photo's address when it may be shown.
    let face: (PersonEntry) -> Face
    let avatars: [URL: Data]
    let today: Day
    let onToggle: () -> Void
    let onRetry: () -> Void
    /// Opens the page of the contact of a row, in a section that `opensContacts`.
    var onOpen: (String) -> Void = { _ in }

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !isFolded {
                content
            }
        }
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .animation(reduceMotion ? nil : .snappy, value: isFolded)
    }

    // MARK: Header

    private var count: Int? {
        if case let .loaded(section, _) = section {
            section.count
        } else {
            nil
        }
    }

    private var header: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: kind.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(kind.colour.initialColour)
                    .frame(width: 32, height: 32)
                    .background(kind.colour.tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                titleAndCount
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .rotationEffect(.degrees(isFolded ? 0 : 90))
                    .accessibilityHidden(true)
            }
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(Text(isFolded ? "dashboard_collapsed" : "dashboard_expanded"))
    }

    @ViewBuilder
    private var titleAndCount: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Text(kind.title)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? nil : .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            if let count {
                Text(count, format: .number)
                    .font(.body)
                    .foregroundStyle(Color.groupedMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch section {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 60)
        case let .failed(error):
            VStack(alignment: .leading, spacing: 8) {
                Text("dashboard_section_failed")
                Text(error.message)
                    .foregroundStyle(Color.groupedMuted)
                Button("vaults_try_again", action: onRetry)
                    .buttonStyle(TextButtonStyle())
                    .accessibilityHint(Text(kind.title))
                    .padding(.leading, -12)
            }
            .font(.subheadline)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        case let .loaded(section, _) where section.entries.isEmpty:
            Text(kind.emptyText)
                .font(.subheadline)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        case let .loaded(section, _):
            rows(section.entries)
            if section.hasMore, let link = kind.linkText {
                separated {
                    // Disabled until the screen it leads to exists in the app.
                    Button {} label: {
                        HStack {
                            Text(link)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: 48)
                    }
                    .disabled(true)
                    .padding(.trailing, 16)
                }
            }
        case .unavailable:
            EmptyView()
        }
    }

    @ViewBuilder
    private func rows(_ entries: DashboardEntries) -> some View {
        switch entries {
        case let .timeline(events):
            ForEach(events.prefix(DashboardSection.rowsShown)) { event in
                row(
                    leading: symbol("calendar", colour: kind.colour),
                    title: event.name,
                    detail: event.participants.isEmpty ? nil : String(
                        format: String(localized: "dashboard_with %@"),
                        event.participants.formatted(.list(type: .and).locale(locale))
                    ),
                    when: lifeEventWhen(event.day, precision: event.precision, today: today, locale: locale)
                )
                .accessibilityElement(children: .combine)
            }
        case let .attention(dates):
            ForEach(dates.prefix(DashboardSection.rowsShown)) { date in
                let leading = if case let .contact(id, name) = date.subject {
                    AnyView(FaceView(face: Face(id: id, name: name), photo: nil))
                } else {
                    AnyView(symbol("bell", colour: kind.colour))
                }
                row(
                    leading: leading,
                    title: date.name,
                    detail: date.subject?.name,
                    when: relativeDay(date.day, today: today, locale: locale)
                )
                .accessibilityElement(children: .combine)
            }
        case let .people(people):
            ForEach(people.prefix(DashboardSection.rowsShown)) { person in
                personRow(person)
            }
        }
    }

    /// A person of Favourite people or Recently viewed: a button opening their page.
    @ViewBuilder
    private func personRow(_ person: PersonEntry) -> some View {
        let face = face(person)
        let row = row(
            leading: AnyView(FaceView(face: face, photo: face.avatarURL.flatMap { avatars[$0] })),
            title: person.name,
            detail: nil,
            when: kind == .recent ? person.viewedAt
                .map { relativeDay(Day($0, calendar: .current), today: today, locale: locale) } : nil,
            opens: kind.opensContacts
        )
        if kind.opensContacts {
            // The button combines its label, as the header does; Voice Control also takes the name
            // alone, without "Today".
            Button { onOpen(person.id) } label: { row }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityInputLabels([Text(verbatim: person.name)])
        } else {
            row
                .accessibilityElement(children: .combine)
        }
    }

    private func symbol(_ name: String, colour: VaultColour) -> AnyView {
        AnyView(
            Image(systemName: name)
                .font(.subheadline)
                .foregroundStyle(colour.initialColour)
                .frame(width: 36, height: 36)
                .background(colour.tint, in: Circle())
                .accessibilityHidden(true)
        )
    }

    /// A row: what it is, a second line, and when, made one VoiceOver element by its caller (or the
    /// button it is the label of). A row that `opens` a page ends with a chevron, as iOS lists do.
    private func row(leading: AnyView, title: String, detail: String?, when: String?, opens: Bool = false) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        return separated {
            let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
            HStack(spacing: 10) {
                layout {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                            .font(.body)
                            .foregroundStyle(Color.ink)
                        if let detail {
                            Text(detail)
                                .font(.subheadline)
                                .foregroundStyle(Color.groupedMuted)
                        }
                    }
                    .frame(maxWidth: isLarge ? nil : .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    if let when, !when.isEmpty {
                        Text(when)
                            .font(.subheadline)
                            .foregroundStyle(Color.groupedMuted)
                            .fixedSize(horizontal: !isLarge, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if opens {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.groupedMuted)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 10)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        } leading: {
            leading
        }
        // The whole row is the button's target, blank space included.
        .contentShape(Rectangle())
    }

    /// Content after a leading view, with a hairline above that starts after it, as iOS lists do.
    private func separated(@ViewBuilder _ content: () -> some View, @ViewBuilder leading: () -> some View = { EmptyView() }) -> some View {
        HStack(spacing: 12) {
            leading()
            content()
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.hairline)
                        .frame(height: 0.5)
                }
        }
        .padding(.leading, 16)
    }
}

extension DashboardSectionKind {
    var title: LocalizedStringResource {
        switch self {
        case .timeline: "dashboard_timeline"
        case .attention: "dashboard_attention"
        case .favourites: "dashboard_favourites"
        case .recent: "dashboard_recent"
        }
    }

    /// Decorative: the title says which section it is.
    var symbol: String {
        switch self {
        case .timeline: "calendar"
        case .attention: "bell"
        case .favourites: "star.fill"
        case .recent: "clock"
        }
    }

    /// Reuses the vault colours, measured at 4.5:1 in light and dark.
    var colour: VaultColour {
        switch self {
        case .timeline: .blue
        case .attention: .rust
        case .favourites: .ochre
        case .recent: .teal
        }
    }

    /// The web's words for a section with nothing in it.
    var emptyText: LocalizedStringResource {
        switch self {
        case .timeline, .attention: "dashboard_nothing_yet"
        case .favourites: "dashboard_nobody_yet"
        case .recent: "dashboard_nobody_opened"
        }
    }

    /// The link to the whole list, when the section has one.
    var linkText: LocalizedStringResource? {
        switch self {
        case .timeline: "dashboard_whole_timeline"
        case .attention: "dashboard_all_reminders"
        case .favourites: "dashboard_all_favourites"
        case .recent: nil
        }
    }
}
