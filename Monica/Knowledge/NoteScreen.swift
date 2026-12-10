// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `NoteScreen` to its `NoteViewModel`.
struct NoteRoute: View {
    @State var viewModel: NoteViewModel
    let onBack: () -> Void
    /// A tab of the vault's tab bar, chosen on the screen.
    let onTab: (VaultTab) -> Void

    var body: some View {
        NoteScreen(
            state: viewModel.state,
            onBack: onBack,
            onTab: onTab,
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onRefresh: { await viewModel.refresh() }
        )
        .task { await viewModel.load() }
    }
}

/// One note of a vault's Knowledge: its title, "Note · folder · Edited…", then its text drawn block
/// by block, under the system bar and above the vault's tab bar. Stateless. See
/// `specs/020-knowledge-folders-notes/contracts/ui.md`, "Note screen".
struct NoteScreen: View {
    let state: NoteUiState
    var onBack: () -> Void = {}
    var onTab: (VaultTab) -> Void = { _ in }
    var onTryAgain: () -> Void = {}
    var onRefresh: () async -> Void = {}
    /// What "Edited 2 days ago" counts from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if let title = state.title {
                    Text(verbatim: title)
                        .font(.title.bold())
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityHeading(.h1)
                }
                switch state.note {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, 48)
                        .accessibilityLabel(Text("knowledge_note_loading"))
                case .notFound:
                    message("knowledge_note_not_found", button: "contact_go_back", action: onBack)
                case let .failed(error):
                    message(error.message, button: "contact_try_again", action: onTryAgain)
                case let .loaded(note, blocks, staleSince):
                    Text(verbatim: KnowledgeText.noteHeader(note, now: now, locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(verbatim: KnowledgeText.noteHeaderLabel(note, locale: locale)))
                    StaleNoticeView(since: staleSince)
                    if blocks.isEmpty {
                        Text("knowledge_note_empty")
                            .font(.body)
                            .foregroundStyle(Color.groupedMuted)
                            .padding(.top, 8)
                    } else {
                        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                            NoteBlockView(block: block)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Links in the note's text in the ink colour, which passes 4.5:1 on the page (WCAG 1.4.3).
        .tint(Color.ink)
        .refreshable { await onRefresh() }
        .background(Color.groupedPage)
        .navigationTitle(Text(verbatim: state.title ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VaultTabBarView(selection: .knowledge, onSelect: onTab)
        }
        .onChange(of: state.note) { _, note in
            switch note {
            case .notFound: AccessibilityNotification.Announcement(String(localized: "knowledge_note_not_found")).post()
            case let .failed(error): AccessibilityNotification.Announcement(String(localized: error.message)).post()
            default: break
            }
        }
        .onChange(of: state.note.staleSince == nil) {
            guard case .loaded = state.note else { return }
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.note.staleSince, now: .now, locale: locale)).post()
        }
    }

    private func message(_ text: LocalizedStringResource, button: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        VStack(spacing: 12) {
            Text(text)
                .font(.headline)
                .foregroundStyle(Color.ink)
            Button(String(localized: button), action: action)
                .buttonStyle(OutlinedButtonStyle())
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}
