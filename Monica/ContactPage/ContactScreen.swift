// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import QuickLook
import SwiftUI

/// Connects `ContactScreen` to its `ContactViewModel`, and opens what the quick actions ask.
struct ContactRoute: View {
    @State var viewModel: ContactViewModel
    let onBack: () -> Void
    /// A tab of the vault's tab bar, chosen on the page.
    let onTab: (VaultTab) -> Void
    let onOpenContact: (String) -> Void
    /// The contact was deleted from "Edit contact": the page closes.
    var onDeleted: (_ name: String) -> Void = { _ in }
    /// "See the whole timeline".
    var onOpenTimeline: () -> Void = {}

    @Environment(\.openURL) private var openURL
    /// "Edit contact", while it is open.
    @State private var editor: ContactEditViewModel?
    /// The section being edited, while its sheet is open.
    @State private var sectionEditor: SectionEditViewModel?

    var body: some View {
        ContactScreen(
            state: viewModel.state,
            onBack: onBack,
            onTab: onTab,
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onRetry: { part in Task { await viewModel.retry(part) } },
            onSelectTab: { viewModel.select($0) },
            onFilter: { viewModel.filter($0) },
            onOpenContact: onOpenContact,
            onAction: { action in
                guard let url = action.url else { return }
                openURL(url) { accepted in
                    if !accepted {
                        viewModel.noAppFor(action.action)
                    }
                }
            },
            onDismissNotice: { viewModel.dismissNotice() },
            onOpenLink: { url in
                openURL(url) { accepted in
                    if !accepted {
                        viewModel.noAppFor(.call)
                    }
                }
            },
            onOpenImage: { viewModel.openImage(at: $0) },
            onShowImage: { viewModel.showImage($0) },
            onCloseGallery: { viewModel.closeGallery() },
            onOpenFile: { file in Task { await viewModel.openFile(file) } },
            onClosePreview: { viewModel.closePreview() },
            // Not tied to the page: a change already sent still completes if the page is left.
            onToggleFavourite: { Task { await viewModel.toggleFavourite() } },
            onDismissFavouriteMessage: { viewModel.dismissFavouriteMessage() },
            onEdit: viewModel.state.contact.value == nil ? nil : { editor = viewModel.makeEditor() },
            onOpenTimeline: onOpenTimeline,
            onEditSection: { sectionEditor = viewModel.makeSectionEditor($0.id) }
        )
        .sheet(isPresented: Binding(get: { editor != nil }, set: {
            if !$0 {
                editor = nil
            }
        })) {
            if let editor {
                ContactEditRoute(
                    viewModel: editor,
                    onSaved: { summary in
                        viewModel.apply(summary)
                        self.editor = nil
                        announceAfterTransition(String(localized: "contact_name_saved"))
                    },
                    onDeleted: {
                        self.editor = nil
                        onDeleted(editor.state.summary.name)
                    },
                    onClose: { self.editor = nil }
                )
            }
        }
        .sheet(isPresented: Binding(get: { sectionEditor != nil }, set: {
            if !$0 {
                sectionEditor = nil
            }
        })) {
            if let sectionEditor {
                SectionEditRoute(
                    viewModel: sectionEditor,
                    onSaved: { summary in
                        self.sectionEditor = nil
                        // Not tied to the sheet: the page reads its pages again once it is closed.
                        Task { await viewModel.sectionSaved(summary) }
                        announceAfterTransition(sectionSavedText(sectionEditor.state.draft.title, locale: .current))
                    },
                    onGone: {
                        self.sectionEditor = nil
                        Task { await viewModel.sectionGone() }
                    },
                    onClose: { self.sectionEditor = nil }
                )
            }
        }
        .task { await viewModel.load() }
        .task(id: viewModel.state.faceAddresses + viewModel.state.imageAddresses + viewModel.state.relatedAddresses) { await viewModel.loadAvatars() }
    }
}

/// A contact's page: the header, the facts, the tabs and what the tab chosen shows, under a floating
/// top bar and above the vault's tab bar. Stateless. See `specs/009-contact-view/contracts/ui.md`.
struct ContactScreen: View {
    let state: ContactUiState
    let onBack: () -> Void
    let onTab: (VaultTab) -> Void
    let onTryAgain: () -> Void
    let onRetry: (ContactPart) -> Void
    let onSelectTab: (ContactTab) -> Void
    let onFilter: (ReminderFilter) -> Void
    let onOpenContact: (String) -> Void
    let onAction: (QuickAction) -> Void
    let onDismissNotice: () -> Void
    var onOpenLink: (URL) -> Void = { _ in }
    var onOpenImage: (URL) -> Void = { _ in }
    var onShowImage: (Int) -> Void = { _ in }
    var onCloseGallery: () -> Void = {}
    var onOpenFile: (TemplateFile) -> Void = { _ in }
    var onClosePreview: () -> Void = {}
    var onToggleFavourite: () -> Void = {}
    var onDismissFavouriteMessage: () -> Void = {}
    /// Opens "Edit contact"; nil while the contact is not loaded.
    var onEdit: (() -> Void)?
    /// "See the whole timeline", on Overview.
    var onOpenTimeline: () -> Void = {}
    /// The pencil of a section on a template page; nil while the contact is not loaded.
    var onEditSection: ((TemplateSection) -> Void)?
    /// What relative times count from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch state.contact {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 48)
                        .accessibilityLabel(Text("contact_loading"))
                case .notFound:
                    message("contact_not_found", button: "contact_go_back", action: onBack)
                case let .failed(error):
                    message(error.message, button: "contact_try_again", action: onTryAgain)
                case .unavailable:
                    EmptyView()
                case let .loaded(summary, _):
                    page(summary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.groupedPage)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            ContactTopBarView(name: state.contact.value?.name, onBack: onBack, onEdit: onEdit)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VaultTabBarView(selection: .people, onSelect: onTab)
        }
        // The navigation bar is hidden: the escape gesture still goes back.
        .accessibilityAction(.escape, onBack)
        .onChange(of: state.contact) { _, contact in
            switch contact {
            case .notFound: AccessibilityNotification.Announcement(String(localized: "contact_not_found")).post()
            case let .failed(error): AccessibilityNotification.Announcement(String(localized: error.message)).post()
            default: break
            }
        }
        .onChange(of: state.preview) { _, preview in
            if case let .failed(_, error) = preview {
                let text = switch error {
                case .unavailable: String(localized: "contact_file_unavailable")
                case .offline: String(localized: "contact_file_offline")
                case let .other(error): String(localized: error.message)
                }
                AccessibilityNotification.Announcement(text).post()
            }
        }
        .onChange(of: state.favourite) { _, favourite in
            let text: String? = switch favourite {
            case .done(isFavourite: true): String(localized: "contact_marked_favourite")
            case .done(isFavourite: false): String(localized: "contact_no_longer_favourite")
            case let .failed(failure): String(localized: favouriteFailureText(failure))
            case .saving, nil: nil
            }
            // High priority: VoiceOver is often still saying the star just tapped.
            if let text {
                var announcement = AttributedString(text)
                announcement.accessibilitySpeechAnnouncementPriority = .high
                AccessibilityNotification.Announcement(announcement).post()
            }
        }
        .onChange(of: state.notice) { _, notice in
            if notice == .noApp {
                AccessibilityNotification.Announcement(String(localized: "contact_no_app")).post()
            }
        }
        .fullScreenCover(isPresented: Binding(get: { state.gallery != nil }, set: {
            if !$0 {
                onCloseGallery()
            }
        })) {
            if let gallery = state.gallery {
                ImageGalleryView(gallery: gallery, images: state.avatars, onShow: onShowImage, onClose: onCloseGallery)
            }
        }
        .quickLookPreview(Binding(get: { state.preview?.readyURL }, set: {
            if $0 == nil {
                onClosePreview()
            }
        }))
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
    }

    @ViewBuilder
    private func page(_ summary: ContactSummary) -> some View {
        let face = state.face ?? Face(id: summary.id, name: summary.name)
        ContactHeaderView(
            summary: summary,
            face: face,
            photo: face.avatarURL.flatMap { state.avatars[$0] },
            isSavingFavourite: state.isSavingFavourite,
            onToggleFavourite: onToggleFavourite
        )
        StaleNoticeView(since: state.staleSince)
            .frame(maxWidth: .infinity)
        QuickActionsView(actions: state.quickActions, onAction: onAction)
        if case let .failed(failure) = state.favourite {
            noticeCard(favouriteFailureText(failure), onDismiss: onDismissFavouriteMessage)
        }
        if state.notice == .noApp {
            noticeCard("contact_no_app", onDismiss: onDismissNotice)
        }
        ContactFactsView(facts: state.facts(now: now, locale: locale))
        ContactTabsView(tabs: state.tabs, selection: state.selectedTab, onSelect: onSelectTab)
        tabContent(summary)
    }

    /// A message of the page, with a way to dismiss it, between the quick actions and the facts.
    private func noticeCard(_ text: LocalizedStringResource, onDismiss: @escaping () -> Void) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 12)
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("contact_dismiss"))
        }
        .padding(.leading, 16)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func tabContent(_ summary: ContactSummary) -> some View {
        switch state.selectedTab {
        case .overview:
            ContactOverviewView(
                state: state,
                contactName: summary.name,
                today: Day(now, calendar: .current),
                onFilter: onFilter,
                onRetry: onRetry,
                onOpenContact: onOpenContact,
                onOpenTimeline: onOpenTimeline
            )
        case .page:
            if let page = state.selectedPage {
                if case let .failed(file, error) = state.preview {
                    fileNotice(file, error)
                }
                TemplatePageView(page: page, contactName: summary.name, context: fieldContext, onEditSection: onEditSection)
            }
        case .relationships:
            switch state.relationships {
            case let .loaded(relationships, _):
                RelationshipsView(
                    relationships: relationships,
                    face: state.face(of:),
                    photos: state.avatars,
                    onOpenContact: onOpenContact
                )
            case let .failed(error):
                PartPlaceholder(error: error, name: "contact_tab_relationships") { onRetry(.relationships) }
            default:
                PartPlaceholder(error: nil, name: "contact_tab_relationships") {}
            }
        }
    }

    private var fieldContext: FieldContext {
        var opening: TemplateFile?
        if case let .loading(file) = state.preview {
            opening = file
        }
        return FieldContext(
            images: state.avatars,
            openingFile: opening,
            onOpenLink: onOpenLink,
            onOpenContact: onOpenContact,
            onOpenImage: onOpenImage,
            onOpenFile: onOpenFile
        )
    }

    /// Why a file could not be opened, with a way to try again or put the message away.
    private func fileNotice(_ file: TemplateFile, _ error: FilePreview.FilePreviewError) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Group {
                    switch error {
                    case .unavailable: Text("contact_file_unavailable")
                    case .offline: Text("contact_file_offline")
                    case let .other(error): Text(error.message)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                if error != .unavailable {
                    Button(String(localized: "contact_try_again")) { onOpenFile(file) }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.action)
                        .frame(minHeight: 44)
                }
            }
            Spacer(minLength: 0)
            Button(action: onClosePreview) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("contact_dismiss"))
        }
        .padding(.leading, 16)
        .padding(.top, 4)
        .background(Color.groupedCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func message(_ text: LocalizedStringResource, button: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        VStack(spacing: 20) {
            Text(text)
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

/// Why the favourite mark was not changed, as the page says it.
func favouriteFailureText(_ failure: FavouriteFailure) -> LocalizedStringResource {
    switch failure {
    case .offline: "contact_favourite_offline"
    case .other: "contact_favourite_failed"
    }
}
