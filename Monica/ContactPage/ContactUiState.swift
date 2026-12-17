// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// One part of the page, as the screen shows it. See `specs/009-contact-view/data-model.md`,
/// "Screen state".
enum PartState<Value: Equatable>: Equatable {
    case loading
    /// The part, and since when it is not up to date when it is the copy kept on the phone.
    case loaded(Value, staleSince: Date?)
    /// It could not be loaded and no copy was kept: the message, and a way to try again.
    case failed(AuthError)
    /// The contact is gone (contact part only).
    case notFound
    /// The instance does not offer it: groups switched off (groups part only).
    case unavailable

    var value: Value? {
        if case let .loaded(value, _) = self {
            value
        } else {
            nil
        }
    }

    var staleSince: Date? {
        if case let .loaded(_, staleSince) = self {
            staleSince
        } else {
            nil
        }
    }

    /// The instance's own answer, not the copy.
    var isFresh: Bool {
        if case .loaded(_, nil) = self {
            true
        } else {
            false
        }
    }
}

/// The tabs of the page: Overview, the contact's template pages, Relationships.
enum ContactTab: Hashable {
    case overview
    case page(String)
    case relationships
}

/// A tab as the tab row draws it.
struct TabItem: Hashable, Identifiable {
    let tab: ContactTab
    /// The page's label; nil for Overview and Relationships, named by the app.
    let label: String?
    /// The number beside the name; nil when zero or not known yet.
    let count: Int?

    var id: ContactTab {
        tab
    }
}

/// One line of the facts card.
struct Fact: Hashable {
    enum Kind: Hashable {
        case lastInTouch, reminders, template
    }

    let kind: Kind
    let value: String
}

/// A message shown once on the page.
enum ContactNotice: Equatable {
    /// No app on the phone can call, write or mail.
    case noApp
}

/// A change of the favourite mark asked from the star. See
/// `specs/012-contact-favorite/data-model.md`, "FavouriteChange".
enum FavouriteChange: Equatable {
    /// Sent, not answered yet: the star shows progress and takes no other tap.
    case saving(wanted: Bool)
    /// The instance confirmed: the contact is, or is no longer, a favourite.
    case done(isFavourite: Bool)
    /// The change was not made; the star keeps its state and the page says why.
    case failed(FavouriteFailure)
}

/// Why the favourite mark could not be changed, as the page says it.
enum FavouriteFailure: Equatable {
    /// The instance could not be reached.
    case offline
    case other(AuthError)
}

/// Images of a page open full screen, and the one shown.
struct Gallery: Equatable {
    let images: [PageImage]
    var index: Int

    var current: PageImage? {
        images.indices.contains(index) ? images[index] : nil
    }
}

/// A file the person opened, on its way to the iPhone's preview.
enum FilePreview: Equatable {
    case loading(TemplateFile)
    /// Written to the copy's `downloads` folder, shown by Quick Look.
    case ready(URL)
    case failed(TemplateFile, FilePreviewError)

    /// The file to show in the preview, once written.
    var readyURL: URL? {
        if case let .ready(url) = self {
            url
        } else {
            nil
        }
    }

    /// Why a file could not be opened, as the page says it.
    enum FilePreviewError: Equatable {
        /// The instance has it no more, or does not give it to this session (404).
        case unavailable
        /// The instance could not be reached.
        case offline
        case other(AuthError)
    }
}

/// One quick action under the header.
struct QuickAction: Hashable {
    let action: ContactAction
    /// What it opens; nil for an action the app does not offer yet (drawn, inactive).
    let url: URL?
}

/// What a contact's page shows: its six parts, each on its own, the tab and reminder filter chosen,
/// and the photo of the face. See `specs/009-contact-view/data-model.md`.
struct ContactUiState: Equatable {
    var vaultID = ""
    var contact: PartState<ContactSummary> = .loading
    var pages: PartState<ContactPages> = .loading
    var reminders: PartState<ContactReminders> = .loading
    var relationships: PartState<ContactRelationships> = .loading
    var groups: PartState<ContactGroups> = .loading
    var timeline: PartState<ContactTimeline> = .loading
    var tab: ContactTab = .overview
    var reminderFilter: ReminderFilter = .all
    /// The instance address photos are asked under; nil offline or signed out.
    var photoBase: String?
    /// The photos loaded so far, by address.
    var avatars: [URL: Data] = [:]
    var notice: ContactNotice?
    /// The images open full screen; nil when none is.
    var gallery: Gallery?
    /// The file being opened, opened or that could not be.
    var preview: FilePreview?
    /// The change of the favourite mark asked last; nil when none, or its message was dismissed.
    var favourite: FavouriteChange?

    /// A change of the favourite mark is under way.
    var isSavingFavourite: Bool {
        if case .saving = favourite {
            true
        } else {
            false
        }
    }

    /// Since when what is shown is not up to date: the oldest copy shown, nil when all is fresh.
    var staleSince: Date? {
        [
            contact.staleSince, pages.staleSince, reminders.staleSince,
            relationships.staleSince, groups.staleSince, timeline.staleSince,
        ].compactMap(\.self).min()
    }

    /// The contact's face: with their photo's address when they have one, from the copy too: its
    /// photo may be kept on the phone.
    var face: Face? {
        guard let summary = contact.value else { return nil }
        return summary.face(vaultID: vaultID, base: photoBase)
    }

    var faceAddresses: [URL] {
        [face?.avatarURL].compactMap(\.self)
    }

    /// The face of somebody linked to the contact: with their photo's address when they have one and
    /// they are not partial, from the copy too: its photo may be kept on the phone.
    func face(of person: Related) -> Face {
        let plain = Face(id: person.id, name: person.name)
        guard person.hasPhoto, !person.isPartial, let base = photoBase else { return plain }
        return PersonEntry(id: person.id, name: person.name, viewedAt: nil, hasPhoto: true).face(vaultID: vaultID, base: base)
    }

    /// Every photo and image the page asks for: the face, the images of the page shown, the people linked.
    var allAddresses: [URL] {
        faceAddresses + pictureAddresses + relatedAddresses
    }

    /// The photos of the people linked to the contact, each address once.
    var relatedAddresses: [URL] {
        var seen = Set<URL>()
        return (relationships.value?.relationships ?? [])
            .compactMap { face(of: $0.other).avatarURL }
            .filter { seen.insert($0).inserted }
    }

    /// The images of the page shown, and its avatar fields, still to load.
    var imageAddresses: [URL] {
        pictureAddresses.filter { avatars[$0] == nil }
    }

    /// The images of the page shown, and its avatar fields, loaded or not: the pictures the phone keeps.
    var pictureAddresses: [URL] {
        guard let page = selectedPage else { return [] }
        var addresses = page.images.map(\.address)
        for field in page.sections.flatMap(\.fields) {
            if case let .avatar(file) = field.display, let address = file.content {
                addresses.append(address)
            }
        }
        return addresses
    }

    /// The facts card: Last in touch, then Reminders once they are known, then Template when
    /// the instance names it.
    func facts(now: Date, locale: Locale) -> [Fact] {
        guard let summary = contact.value else { return [] }
        var facts = [Fact(kind: .lastInTouch, value: lastInTouchText(summary.lastInTouch, now: now, locale: locale))]
        if let reminders = reminders.value {
            facts.append(Fact(kind: .reminders, value: awaitingText(reminders.awaitingCount, locale: locale)))
        }
        if let template = summary.templateName, !template.isEmpty {
            facts.append(Fact(kind: .template, value: template))
        }
        return facts
    }

    /// Overview, each template page with its count, Relationships with its total.
    var tabs: [TabItem] {
        let pages = (pages.value?.pages ?? []).map { TabItem(tab: .page($0.id), label: $0.label, count: $0.count) }
        let total = relationships.value?.total ?? 0
        return [TabItem(tab: .overview, label: nil, count: nil)] + pages
            + [TabItem(tab: .relationships, label: nil, count: total == 0 ? nil : total)]
    }

    /// The tab shown: Overview when the page chosen is no longer in the answer.
    var selectedTab: ContactTab {
        tabs.contains { $0.tab == tab } ? tab : .overview
    }

    /// The template page of the tab shown, if it is one.
    var selectedPage: TemplatePage? {
        guard case let .page(id) = selectedTab else { return nil }
        return pages.value?.pages.first { $0.id == id }
    }

    /// Call and message with a phone, mail with an email, then the life event action, inactive.
    var quickActions: [QuickAction] {
        let reach = pages.value?.reachableBy ?? Reach()
        var actions: [QuickAction] = []
        if let phone = reach.phone {
            actions.append(QuickAction(action: .call, url: contactLink(.call, to: phone)))
            actions.append(QuickAction(action: .message, url: contactLink(.message, to: phone)))
        }
        if let email = reach.email {
            actions.append(QuickAction(action: .mail, url: contactLink(.mail, to: email)))
        }
        return actions.filter { $0.url != nil } + [QuickAction(action: .event, url: nil)]
    }
}
