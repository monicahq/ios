// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// A contact's page: six parts, each shown from the copy kept on the phone at once, then replaced by
/// the instance's answer on its own. Offline, each copy stays, said not up to date; a part that
/// fails never blanks the others. The only change written to the instance is the favourite mark,
/// shown once the instance confirms it. See `specs/009-contact-view/data-model.md` and
/// `specs/012-contact-favorite/data-model.md`, "State transitions".
@MainActor
@Observable
final class ContactViewModel {
    private(set) var state: ContactUiState
    let vaultID: String
    let contactID: String
    private let repository: ContactPageRepository
    private let avatars: AvatarRepository
    private let files: ContactFileRepository
    private let search: SearchRepository

    init(
        vaultID: String,
        contactID: String,
        repository: ContactPageRepository,
        avatars: AvatarRepository,
        files: ContactFileRepository,
        search: SearchRepository
    ) {
        self.vaultID = vaultID
        self.contactID = contactID
        self.repository = repository
        self.avatars = avatars
        self.files = files
        self.search = search
        state = ContactUiState(vaultID: vaultID)
    }

    /// Loads every part, all at once.
    func load() async {
        state.photoBase = repository.instanceBase
        await withTaskGroup(of: Void.self) { group in
            for part in ContactPart.allCases {
                group.addTask { await self.loadPart(part) }
            }
        }
        // After every part answered, so none writes its copy back once the contact is gone.
        if state.contact == .notFound {
            repository.forget(vaultID: vaultID, contactID: contactID)
        }
    }

    func tryAgain() async {
        await load()
    }

    /// Loads one part again, after it failed.
    func retry(_ part: ContactPart) async {
        await loadPart(part)
    }

    func select(_ tab: ContactTab) {
        state.tab = tab
    }

    func filter(_ filter: ReminderFilter) {
        state.reminderFilter = filter
    }

    /// No app on the phone opened what an action asked: says so once.
    func noAppFor(_: ContactAction) {
        state.notice = .noApp
    }

    func dismissNotice() {
        state.notice = nil
    }

    /// Loads the photo of the face, the photos of the people linked, and the images of the page shown,
    /// when not loaded yet. A photo that cannot be loaded leaves the initials; an image, its placeholder.
    func loadAvatars() async {
        let pictures = Set(state.pictureAddresses)
        for address in state.allAddresses {
            if let data = await avatars.avatar(at: address, kind: pictures.contains(address) ? .picture : .face) {
                state.avatars[address] = data
            }
        }
    }

    /// Shows at once the photos and images of the page that the phone already holds.
    private func seedPhotos() {
        let missing = state.allAddresses.filter { state.avatars[$0] == nil }
        state.avatars.merge(avatars.cached(at: missing)) { current, _ in current }
    }

    // MARK: Favourite

    /// Asks the instance for the opposite of the mark shown, one change at a time; the star changes
    /// only with the instance's answer, and a failure says why.
    func toggleFavourite() async {
        guard let summary = state.contact.value, !state.isSavingFavourite else { return }
        state.favourite = .saving(wanted: !summary.isFavourite)
        do {
            let answer = try await repository.setFavourite(!summary.isFavourite, vaultID: vaultID, contactID: contactID)
            state.contact = .loaded(answer, staleSince: nil)
            state.favourite = .done(isFavourite: answer.isFavourite)
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                state.favourite = nil
            case .notFound:
                state.favourite = nil
                state.contact = .notFound
                repository.forget(vaultID: vaultID, contactID: contactID)
            case let .failed(error) where error.isNetwork:
                state.favourite = .failed(.offline)
            case let .failed(error):
                state.favourite = .failed(.other(error))
            case .invalid:
                state.favourite = .failed(.other(.unexpectedAnswer))
            }
        }
    }

    func dismissFavouriteMessage() {
        state.favourite = nil
    }

    // MARK: Editing

    /// "Edit contact" on the contact shown, from the copy when that is all there is; nil while the
    /// contact is not loaded.
    func makeEditor() -> ContactEditViewModel? {
        guard let summary = state.contact.value else { return nil }
        return ContactEditViewModel(
            vaultID: vaultID, contactID: contactID, summary: summary, staleSince: state.contact.staleSince, repository: repository
        )
    }

    /// The contact as the instance answered a change made in "Edit contact".
    func apply(_ summary: ContactSummary) {
        state.contact = .loaded(summary, staleSince: nil)
    }

    /// The pencil of a section: its editor, opened from the pages shown, a copy not up to date
    /// included; nil when the section is not on the pages or holds nothing that can be changed.
    func makeSectionEditor(_ sectionID: String) -> SectionEditViewModel? {
        let sections = state.pages.value?.pages.flatMap(\.sections) ?? []
        guard let section = sections.first(where: { $0.id == sectionID }), section.isEditable else { return nil }
        return SectionEditViewModel(
            vaultID: vaultID,
            contactID: contactID,
            section: section,
            staleSince: state.pages.staleSince,
            repository: repository,
            search: search
        )
    }

    /// A section was saved: the contact as the instance answered it, then the pages and the
    /// reminders read again, the only parts a section changes (016 research.md R9).
    func sectionSaved(_ summary: ContactSummary) async {
        apply(summary)
        async let pages: Void = loadPart(.pages)
        async let reminders: Void = loadPart(.reminders)
        _ = await (pages, reminders)
    }

    /// The section edited is no longer on the instance: the whole page is read again.
    func sectionGone() async {
        await load()
    }

    // MARK: Images and files

    /// Opens the images of the page shown full screen, on the one tapped.
    func openImage(at address: URL) {
        guard let images = state.selectedPage?.images, let index = images.firstIndex(where: { $0.address == address }) else { return }
        state.gallery = Gallery(images: images, index: index)
    }

    func showImage(_ index: Int) {
        guard let gallery = state.gallery, gallery.images.indices.contains(index) else { return }
        state.gallery?.index = index
    }

    func closeGallery() {
        state.gallery = nil
    }

    /// Fetches a file and hands it to the preview; says why when it cannot.
    func openFile(_ file: TemplateFile) async {
        state.preview = .loading(file)
        do {
            let url = try await files.download(file)
            // Closed or replaced while it came: not shown, not kept.
            guard state.preview == .loading(file) else {
                files.remove(url)
                return
            }
            state.preview = .ready(url)
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                state.preview = nil
            case .notFound:
                state.preview = .failed(file, .unavailable)
            case .failed(.unreachable), .failed(.timeout):
                state.preview = .failed(file, .offline)
            case let .failed(error):
                state.preview = .failed(file, .other(error))
            case .invalid:
                state.preview = .failed(file, .other(.unexpectedAnswer))
            }
        }
    }

    /// Closes the preview, or the message of a file that could not be opened; a file shown is
    /// removed from the phone.
    func closePreview() {
        if case let .ready(url) = state.preview {
            files.remove(url)
        }
        state.preview = nil
    }

    // MARK: Loading

    private func loadPart(_ part: ContactPart) async {
        let cached = repository.cachedPart(part, vaultID: vaultID, contactID: contactID)
        // A "not up to date" line already shown stays until the instance answers.
        let shownStale = staleSince(of: part)
        show(cached.map { .loaded($0.value, staleSince: shownStale) } ?? .loading, part: part)
        seedPhotos()
        do {
            try await show(.loaded(repository.part(part, vaultID: vaultID, contactID: contactID), staleSince: nil), part: part)
            seedPhotos()
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled):
                break
            case .notFound where part == .contact:
                state.contact = .notFound
            case .notFound where part == .groups:
                // Groups are not switched on for the account.
                state.groups = .unavailable
            case let .failed(error):
                show(cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(error), part: part)
            case .notFound, .invalid:
                show(cached.map { .loaded($0.value, staleSince: $0.updatedAt) } ?? .failed(.unexpectedAnswer), part: part)
            }
        }
    }

    /// What a part is when loaded, unwrapped into its typed state.
    private enum Shown {
        case loading
        case loaded(ContactPartContent, staleSince: Date?)
        case failed(AuthError)
    }

    private func show(_ shown: Shown, part: ContactPart) {
        switch shown {
        case .loading:
            reset(part, to: .loading)
        case let .failed(error):
            reset(part, to: .failed(error))
        case let .loaded(content, staleSince):
            switch content {
            case let .contact(value): state.contact = .loaded(value, staleSince: staleSince)
            case let .pages(value): state.pages = .loaded(value, staleSince: staleSince)
            case let .reminders(value): state.reminders = .loaded(value, staleSince: staleSince)
            case let .relationships(value): state.relationships = .loaded(value, staleSince: staleSince)
            case let .groups(value): state.groups = .loaded(value, staleSince: staleSince)
            case let .timeline(value): state.timeline = .loaded(value, staleSince: staleSince)
            }
        }
    }

    /// Sets a part to a state that holds no value.
    private func reset(_ part: ContactPart, to value: PartStateWithoutValue) {
        switch part {
        case .contact: state.contact = value.typed()
        case .pages: state.pages = value.typed()
        case .reminders: state.reminders = value.typed()
        case .relationships: state.relationships = value.typed()
        case .groups: state.groups = value.typed()
        case .timeline: state.timeline = value.typed()
        }
    }

    private func staleSince(of part: ContactPart) -> Date? {
        switch part {
        case .contact: state.contact.staleSince
        case .pages: state.pages.staleSince
        case .reminders: state.reminders.staleSince
        case .relationships: state.relationships.staleSince
        case .groups: state.groups.staleSince
        case .timeline: state.timeline.staleSince
        }
    }
}

/// A part's state that holds no value, whatever the part.
private enum PartStateWithoutValue {
    case loading
    case failed(AuthError)

    func typed<Value>() -> PartState<Value> {
        switch self {
        case .loading: .loading
        case let .failed(error): .failed(error)
        }
    }
}
