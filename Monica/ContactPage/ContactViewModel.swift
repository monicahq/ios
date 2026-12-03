import Foundation
import Observation

/// A contact's page: six parts, each shown from the copy kept on the phone at once, then replaced by
/// the instance's answer on its own. Offline, each copy stays, said not up to date; a part that
/// fails never blanks the others. Nothing is written to the instance. See
/// `specs/009-contact-view/data-model.md`, "State transitions".
@MainActor
@Observable
final class ContactViewModel {
    private(set) var state: ContactUiState
    let vaultID: String
    let contactID: String
    private let repository: ContactPageRepository
    private let avatars: AvatarRepository

    init(vaultID: String, contactID: String, repository: ContactPageRepository, avatars: AvatarRepository) {
        self.vaultID = vaultID
        self.contactID = contactID
        self.repository = repository
        self.avatars = avatars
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

    /// Loads the photo of the face when it is not loaded yet. A photo that cannot be loaded leaves
    /// the initials.
    func loadAvatars() async {
        for address in state.faceAddresses where state.avatars[address] == nil {
            if let data = await avatars.avatar(at: address) {
                state.avatars[address] = data
            }
        }
    }

    // MARK: Loading

    private func loadPart(_ part: ContactPart) async {
        let cached = repository.cachedPart(part, vaultID: vaultID, contactID: contactID)
        // A "not up to date" line already shown stays until the instance answers.
        let shownStale = staleSince(of: part)
        show(cached.map { .loaded($0.value, staleSince: shownStale) } ?? .loading, part: part)
        do {
            try await show(.loaded(repository.part(part, vaultID: vaultID, contactID: contactID), staleSince: nil), part: part)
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
