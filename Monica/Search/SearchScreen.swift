// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `SearchScreen` to its `SearchViewModel`.
struct SearchRoute: View {
    @State var viewModel: SearchViewModel
    /// Opens a person's page, in the vault they were found in.
    var onOpen: (_ vaultID: String, _ contactID: String) -> Void = { _, _ in }

    var body: some View {
        SearchScreen(
            state: viewModel.state,
            onQuery: { viewModel.setQuery($0) },
            onSubmit: { viewModel.searchNow() },
            onScope: { viewModel.select($0) },
            onTryAgain: { viewModel.tryAgain() },
            onLoadMore: { Task { await viewModel.loadMore() } },
            onRetryPage: { Task { await viewModel.retryPage() } },
            onOpen: onOpen
        )
    }
}

/// The vault search: the system search bar, the choice of this vault or every vault, then the
/// people found or what the search says. Pushed above the vault, with the navigation bar and its
/// back button. Stateless. See `specs/008-contact-search/contracts/ui.md`.
struct SearchScreen: View {
    /// How close to the end of the loaded rows a row asks for the next page.
    static let rowsBeforeEnd = 5

    let state: SearchUiState
    let onQuery: (String) -> Void
    let onSubmit: () -> Void
    let onScope: (SearchScope) -> Void
    let onTryAgain: () -> Void
    let onLoadMore: () -> Void
    let onRetryPage: () -> Void
    /// Opens a person's page, in the vault they were found in.
    var onOpen: (_ vaultID: String, _ contactID: String) -> Void = { _, _ in }
    /// What the offline notice counts from: now, or a fixed date in previews.
    var now: Date = .now
    /// Whether the search bar is active, keyboard up: it is when the screen arrives.
    @State private var isSearchPresented = false

    @Environment(\.locale) private var locale

    var body: some View {
        Group {
            if showsList {
                results
            } else {
                // Scrolls at the largest text sizes rather than cutting the message.
                ScrollView {
                    message
                        .padding(.top, 24)
                        .padding(.horizontal, 16)
                }
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.groupedPage)
        .safeAreaInset(edge: .top, spacing: 0) {
            scopePicker
        }
        .navigationTitle(Text("search_title"))
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .searchable(
            text: Binding(get: { state.query }, set: { onQuery($0) }),
            isPresented: $isSearchPresented,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text("search_placeholder")
        )
        .onSubmit(of: .search, onSubmit)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .onAppear { isSearchPresented = true }
        .onChange(of: state.announcement(locale: locale)) { _, announcement in
            guard let announcement else { return }
            var spoken = AttributedString(announcement)
            // Said under the person's typing, rather than cutting the echo of their keys.
            if state.phase == .tooShort {
                spoken.accessibilitySpeechAnnouncementPriority = .low
            }
            AccessibilityNotification.Announcement(spoken).post()
        }
        .onChange(of: state.pageFailed) { _, error in
            if error != nil {
                AccessibilityNotification.Announcement(String(localized: "people_page_failed")).post()
            }
        }
    }

    /// The results are a list; every other phase is one message.
    private var showsList: Bool {
        switch state.phase {
        case .found, .offline: true
        default: false
        }
    }

    private var scopePicker: some View {
        Picker(selection: Binding(get: { state.scope }, set: { onScope($0) })) {
            Text("search_scope_vault").tag(SearchScope.vault)
            Text("search_scope_account").tag(SearchScope.account)
        } label: {
            Text("search_scope_label")
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.groupedPage)
    }

    // MARK: Results

    private var results: some View {
        List {
            if case let .offline(people, since) = state.phase {
                Section {
                    offlineNotice(since: since)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                if people.isEmpty {
                    Section {
                        messageText(
                            title: Text(verbatim: state.offlineNothing(locale: locale)),
                            body: nil,
                            symbol: "magnifyingglass",
                            retry: true
                        )
                    }
                    .listRowBackground(Color.clear)
                } else {
                    rows(people)
                }
            } else {
                rows(state.people, header: state.countLine(locale: locale))
                paging
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
    }

    private func rows(_ people: [PersonFound], header: String? = nil) -> some View {
        let lastRows = Set(people.suffix(Self.rowsBeforeEnd).map(\.id))
        return Section {
            ForEach(people) { person in
                Button {
                    onOpen(person.vaultID, person.id)
                } label: {
                    SearchRowView(person: person, words: state.words, showsVault: state.showsVault)
                }
                .buttonStyle(.plain)
                .onAppear {
                    if lastRows.contains(person.id) {
                        onLoadMore()
                    }
                }
            }
        } header: {
            if let header {
                HStack(spacing: 8) {
                    Text(verbatim: header)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                        .textCase(nil)
                    if state.isSearching {
                        ProgressView()
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(state.isSearching ? Text("search_searching") : Text(verbatim: ""))
            }
        }
    }

    @ViewBuilder private var paging: some View {
        if let error = state.pageFailed {
            Section {
                VStack(spacing: 12) {
                    Text("people_page_failed")
                        .foregroundStyle(Color.ink)
                    Text(error.message)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                    Button(String(localized: "vaults_try_again"), action: onRetryPage)
                        .buttonStyle(OutlinedButtonStyle())
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        } else if state.isLoadingMore {
            ProgressView()
                .accessibilityLabel(Text("search_loading_more"))
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        }
    }

    /// Partial results, and since when: in words, never by colour alone.
    private func offlineNotice(since: Date) -> some View {
        // Moves on by itself: "1 minute ago" becomes "2 minutes ago".
        TimelineView(.everyMinute) { context in
            Label {
                Text(verbatim: Monica.offlineNotice(since: since, now: max(context.date, now), locale: locale))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "icloud.slash")
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color.groupedMuted)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Messages

    @ViewBuilder private var message: some View {
        switch state.phase {
        case .idle:
            messageText(title: Text("search_idle_title"), body: Text("search_idle_body"), symbol: "magnifyingglass", retry: false)
        case .tooShort:
            messageText(title: Text("search_too_short"), body: nil, symbol: "character.cursor.ibeam", retry: false)
        case .searching:
            ProgressView()
                .controlSize(.large)
                .padding(.top, 40)
                .accessibilityLabel(Text("search_title"))
        case .nothing:
            messageText(
                title: Text(verbatim: state.nothingTitle(locale: locale)),
                body: Text(state.nothingHint),
                symbol: "magnifyingglass",
                retry: false
            )
        case .needsConnection:
            messageText(title: Text("search_needs_connection"), body: nil, symbol: "wifi.slash", retry: true)
        case .unavailable:
            messageText(
                title: Text("search_unavailable_title"),
                body: Text("search_unavailable_body"),
                symbol: "exclamationmark.magnifyingglass",
                retry: true
            )
        case let .failed(error):
            messageText(title: Text(error.message), body: nil, symbol: "exclamationmark.triangle", retry: true)
        case .found, .offline:
            EmptyView()
        }
    }

    /// The system's empty-content message, with "Try Again" when asking again can help.
    private func messageText(title: Text, body: Text?, symbol: String, retry: Bool) -> some View {
        ContentUnavailableView {
            Label {
                title
            } icon: {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
        } description: {
            if let body {
                body
            }
        } actions: {
            if retry {
                Button(String(localized: "vaults_try_again"), action: onTryAgain)
                    .buttonStyle(OutlinedButtonStyle())
            }
        }
    }
}
