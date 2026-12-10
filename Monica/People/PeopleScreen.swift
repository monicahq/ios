// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// Connects `PeopleScreen` to its `PeopleViewModel`.
struct PeopleRoute: View {
    @State var viewModel: PeopleViewModel
    let account: AccountBadge
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    /// Opens a person's page.
    var onOpen: (String) -> Void = { _ in }

    var body: some View {
        PeopleScreen(
            state: viewModel.state,
            account: account,
            onQuery: { viewModel.setQuery($0) },
            onFilter: { filter in Task { await viewModel.select(filter) } },
            onLoadMore: { Task { await viewModel.loadMore() } },
            onRetryPage: { Task { await viewModel.retryPage() } },
            onTryAgain: { Task { await viewModel.tryAgain() } },
            onRowAppear: { row in Task { await viewModel.loadAvatar(for: row) } },
            onAccount: onAccount,
            onSwitchVault: onSwitchVault,
            onAllVaults: onAllVaults,
            onOpen: onOpen
        )
        .task { await viewModel.load() }
    }
}

/// The people of a vault: a search field, the three filters, then the people in cards by first
/// letter, under the vault's floating top bar. Stateless. See
/// `specs/007-contacts-list/contracts/ui.md`.
struct PeopleScreen: View {
    /// How close to the end of the loaded rows a row asks for the next page.
    static let rowsBeforeEnd = 5

    let state: PeopleUiState
    let account: AccountBadge
    let onQuery: (String) -> Void
    let onFilter: (ContactFilter) -> Void
    let onLoadMore: () -> Void
    let onRetryPage: () -> Void
    let onTryAgain: () -> Void
    let onRowAppear: (ContactRow) -> Void
    let onAccount: () -> Void
    let onSwitchVault: (String) -> Void
    let onAllVaults: () -> Void
    /// Opens a person's page.
    var onOpen: (String) -> Void = { _ in }
    /// What "last spoke" counts from: now, or a fixed date in previews.
    var now: Date = .now

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    header
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                content
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            // Room for the letter index, so it never covers "last spoke".
            .contentMargins(.trailing, showsIndex ? 24 : 0, for: .scrollContent)
            .overlay(alignment: .trailing) {
                if showsIndex {
                    LetterIndexView(
                        letters: state.letters,
                        next: { state.letter(after: $0) },
                        previous: { state.letter(before: $0) },
                        onPick: { letter in
                            guard let id = state.group(for: letter)?.id else { return }
                            if reduceMotion {
                                proxy.scrollTo(id, anchor: .top)
                            } else {
                                withAnimation(.snappy) { proxy.scrollTo(id, anchor: .top) }
                            }
                        }
                    )
                }
            }
        }
        .background(Color.groupedPage)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            VaultTopBarView(
                vault: state.vault.vault,
                vaults: state.vaults,
                account: account,
                onAccount: onAccount,
                onSwitchVault: onSwitchVault,
                onAllVaults: onAllVaults
            ) {
                VaultTopBarButton(symbol: "ellipsis", label: "people_more")
            }
        }
        .onChange(of: state.vault) { _, vault in
            if vault == .notFound {
                AccessibilityNotification.Announcement(String(localized: "vault_not_found")).post()
            }
        }
        .onChange(of: state.list) { _, list in
            if case let .failed(error) = list {
                AccessibilityNotification.Announcement(String(localized: error.message)).post()
            }
        }
        .onChange(of: state.pageFailed) { _, error in
            if error != nil {
                AccessibilityNotification.Announcement(String(localized: "people_page_failed")).post()
            }
        }
        .onChange(of: state.empty) { _, empty in
            if empty == .noResults {
                AccessibilityNotification.Announcement(String(localized: "people_no_results")).post()
            }
        }
        .onChange(of: state.staleSince == nil) {
            AccessibilityNotification.Announcement(staleAnnouncement(since: state.staleSince, now: .now, locale: locale)).post()
        }
    }

    /// The letter index shows beside people, except at accessibility text sizes.
    private var showsIndex: Bool {
        !dynamicTypeSize.isAccessibilitySize && state.empty == nil && !state.letters.isEmpty
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("people_title")
                .font(.largeTitle.bold())
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            searchField
            Picker(selection: Binding(get: { state.filter }, set: { onFilter($0) })) {
                Text("people_filter_all").tag(ContactFilter.all)
                Text("people_filter_favourites").tag(ContactFilter.favourites)
                Text("people_filter_partial").tag(ContactFilter.partial)
            } label: {
                Text("people_filter")
            }
            .pickerStyle(.segmented)
            StaleNoticeView(since: state.staleSince)
        }
        .padding(.bottom, 8)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.groupedMuted)
                .accessibilityHidden(true)
            TextField(text: Binding(get: { state.query }, set: { onQuery($0) })) {
                Text("people_search")
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .foregroundStyle(Color.ink)
            .accessibilityLabel(Text("people_search_label"))
            .accessibilityAddTraits(.isSearchField)
            if !state.query.isEmpty {
                Button {
                    onQuery("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.groupedMuted)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("people_clear_search"))
            }
        }
        .padding(.leading, 12)
        .frame(minHeight: 44)
        .background(Color.hairline, in: Capsule())
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if state.vault == .notFound {
            message("vault_not_found", hint: nil, button: "vault_back_to_list", action: onAllVaults)
        } else {
            switch state.list {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            case let .failed(error):
                message(error.message, hint: nil, button: "vaults_try_again", action: onTryAgain)
            case .loaded:
                switch state.empty {
                case .nobody:
                    message("people_nobody", hint: nil, button: nil, action: {})
                case .noResults:
                    message("people_no_results", hint: "people_no_results_hint", button: nil, action: {})
                case nil:
                    people
                }
            }
        }
    }

    @ViewBuilder private var people: some View {
        let today = Day(now, calendar: .current)
        let lastRows = Set(state.rows.suffix(Self.rowsBeforeEnd).map(\.id))
        ForEach(state.groups) { group in
            Section {
                ForEach(group.rows) { row in
                    let face = state.face(of: row)
                    Button {
                        onOpen(row.id)
                    } label: {
                        PeopleRowView(row: row, face: face, photo: face.avatarURL.flatMap { state.avatars[$0] }, today: today)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        onRowAppear(row)
                        if lastRows.contains(row.id) {
                            onLoadMore()
                        }
                    }
                }
            } header: {
                Text(verbatim: group.letter)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityAddTraits(.isHeader)
            }
        }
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
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        }
    }

    private func message(
        _ text: LocalizedStringResource, hint: LocalizedStringResource?, button: LocalizedStringResource?, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Text(text)
                .font(.headline)
                .foregroundStyle(Color.ink)
            if let hint {
                Text(hint)
                    .font(.subheadline)
                    .foregroundStyle(Color.groupedMuted)
            }
            if let button {
                Button(String(localized: button), action: action)
                    .buttonStyle(OutlinedButtonStyle())
                    .padding(.top, 12)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .listRowBackground(Color.clear)
    }
}
