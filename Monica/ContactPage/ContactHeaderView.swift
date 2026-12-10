// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The floating top bar of a contact's page: Back, then Edit, which opens "Edit contact", and More
/// options, inactive until it does something. Stateless. See `specs/009-contact-view/contracts/ui.md`
/// and `specs/014-contact-edit/contracts/ui.md`.
struct ContactTopBarView: View {
    /// The contact's name, said by More options; nil until known.
    let name: String?
    let onBack: () -> Void
    /// Opens "Edit contact"; nil while the contact is not loaded, which leaves Edit inactive.
    var onEdit: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            VaultTopBarButton(symbol: "chevron.left", label: "contact_back", action: onBack)
            Spacer(minLength: 0)
            Button { onEdit?() } label: {
                Text("contact_edit")
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 44)
                    .floatingCapsule()
            }
            .buttonStyle(FloatingButtonStyle())
            .disabled(onEdit == nil)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityShowsLargeContentViewer { Text("contact_edit") }
            VaultTopBarButton(symbol: "ellipsis", label: name.map { "contact_more_options_for \($0)" } ?? "contact_more_options")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background {
            // What scrolls fades under the floating controls, as on the vault's screens.
            LinearGradient(
                stops: [.init(color: Color.groupedPage, location: 0.55), .init(color: Color.groupedPage.opacity(0), location: 1)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        }
    }
}

/// Who the contact is: the large face with the favourite star, the name, the age and template, and
/// the badges. Stateless: the star only forwards its tap.
struct ContactHeaderView: View {
    let summary: ContactSummary
    let face: Face
    let photo: Data?
    /// A change of the favourite mark is under way: the star shows progress and takes no tap.
    let isSavingFavourite: Bool
    let onToggleFavourite: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 8) {
            // The face is capped in size, so the star keeps a fixed size too. The wrapper is the
            // element VoiceOver reads, as FaceView hides itself; the star, laid over it, is read after.
            ZStack {
                FaceView(face: face, photo: photo, size: 104, maxSize: 140)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(faceLabel))
            .accessibilityAddTraits(.isImage)
            .overlay(alignment: .bottomTrailing) {
                FavouriteStarButton(
                    isFavourite: summary.isFavourite,
                    isSaving: isSavingFavourite,
                    name: summary.name,
                    action: onToggleFavourite
                )
                // The 44 pt target is wider than the badge: it overhangs the face's corner so the badge
                // sits where it always did.
                .offset(x: 4, y: 4)
            }
            Text(verbatim: summary.name)
                .font(.largeTitle.bold())
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle = contactSubtitle(summary, locale: locale) {
                Text(verbatim: subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !badges.isEmpty {
                HStack(spacing: 6) {
                    ForEach(badges, id: \.key) { badge in
                        Text(badge)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.hairline, in: Capsule())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// "Chandler Bing, favourite": the star is said with the face, never alone.
    private var faceLabel: String {
        summary.isFavourite
            ? "\(summary.name), \(localizedText("contact_favourite", locale: locale).lowercased(with: locale))"
            : summary.name
    }

    private var badges: [LocalizedStringResource] {
        [
            summary.isMe ? "contact_you" : nil,
            summary.isPartial ? "contact_partial" : nil,
            summary.isArchived ? "contact_archived" : nil,
        ].compactMap(\.self)
    }
}

/// The star on the face: filled on the favourite colour for a favourite, outlined otherwise, and a
/// button that asks for the opposite. See `specs/012-contact-favorite/contracts/ui.md`.
struct FavouriteStarButton: View {
    let isFavourite: Bool
    let isSaving: Bool
    let name: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                if isSaving {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(isFavourite ? Color.onFavourite : Color.groupedMuted)
                } else {
                    Image(systemName: isFavourite ? "star.fill" : "star")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(isFavourite ? Color.onFavourite : Color.groupedMuted)
                }
            }
            .frame(width: 30, height: 30)
            .background(isFavourite ? Color.favourite : Color.groupedCard, in: Circle())
            .overlay {
                // At least 3:1 against the page and the card, so the outlined badge reads as a control.
                if !isFavourite {
                    Circle().strokeBorder(Color.faceOutline)
                }
            }
            .padding(3)
            .background(Color.groupedPage, in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isFavourite)
        .accessibilityLabel(Text(isFavourite ? "contact_remove_from_favourites \(name)" : "contact_add_to_favourites \(name)"))
        .accessibilityAddTraits(isFavourite ? .isSelected : [])
    }
}

/// The ways to reach the contact, as tiles: call, message and mail when the contact has a phone or
/// an email, then a life event, inactive. Wrapped two by two at accessibility text sizes. Stateless.
struct QuickActionsView: View {
    let actions: [QuickAction]
    let onAction: (QuickAction) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 10),
            count: dynamicTypeSize.isAccessibilitySize ? 2 : max(actions.count, 1)
        )
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(actions, id: \.self) { action in
                Button {
                    onAction(action)
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: action.action.symbol)
                            .font(.title3)
                            .accessibilityHidden(true)
                        Text(action.action.caption)
                            .font(.footnote.weight(.medium))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(action.url == nil ? Color.groupedMuted : Color.action)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .padding(.vertical, 6)
                    .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                // The life event action is inactive until writing exists in the app.
                .disabled(action.url == nil)
                .accessibilityLabel(Text(action.action.label))
            }
        }
    }
}

extension ContactAction {
    var symbol: String {
        switch self {
        case .call: "phone.fill"
        case .message: "message.fill"
        case .mail: "envelope.fill"
        case .event: "calendar.badge.plus"
        }
    }

    var caption: LocalizedStringResource {
        switch self {
        case .call: "contact_call"
        case .message: "contact_message"
        case .mail: "contact_email"
        case .event: "contact_life_event"
        }
    }

    var label: LocalizedStringResource {
        switch self {
        case .event: "contact_add_life_event"
        default: caption
        }
    }
}
