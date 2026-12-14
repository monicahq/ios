// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The signed-in app's home: the list of vaults, the screens it opens and its sheets, or the settings
/// page the menu opened; and the settings menu over them.
struct VaultsRoute: View {
    @State var viewModel: VaultsViewModel
    @State var account: AccountViewModel
    let makeDashboard: (String) -> DashboardViewModel
    let makePeople: (String) -> PeopleViewModel
    let makeKnowledge: (String) -> KnowledgeViewModel
    let makeSearch: (String) -> SearchViewModel
    let makeContact: (_ vaultID: String, _ contactID: String) -> ContactViewModel
    let makeTimeline: (_ vaultID: String, _ contactID: String) -> ContactTimelineViewModel
    let makeNote: (NoteDestination) -> NoteViewModel
    let makeNewVault: (_ offersDefault: Bool) -> NewVaultViewModel
    let makeProfile: () -> ProfileViewModel
    let makePreferences: () -> PreferencesViewModel
    let makeLogs: () -> LogsViewModel
    let makeEmails: () -> EmailsViewModel
    let makeEmail: (EmailSent) -> EmailViewModel

    /// Kept while a settings page shows, so coming back lands where the person was.
    @State private var path: [VaultsDestination] = []
    @State private var newVault: NewVaultViewModel?
    /// The last tab chosen on the tab bar of a contact's page.
    @State private var tabRequest: VaultTabRequest?
    @State private var pageAtMenuOpen: SettingsPage?
    @State private var menuClosings = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                switch account.state.page {
                case .profile:
                    ProfileRoute(
                        viewModel: makeProfile(),
                        account: account.state.badge,
                        onAccount: { account.openMenu() },
                        onChanged: { Task { await account.reloadProfile() } }
                    )
                case .preferences:
                    PreferencesRoute(
                        viewModel: makePreferences(),
                        account: account.state.badge,
                        onAccount: { account.openMenu() }
                    )
                case .logs:
                    LogsRoute(
                        viewModel: makeLogs(),
                        account: account.state.badge,
                        onAccount: { account.openMenu() },
                        makeEmails: makeEmails,
                        makeEmail: makeEmail
                    )
                case nil:
                    vaults
                }
                if account.state.isMenuOpen {
                    SettingsMenuScrim { account.closeMenu() }
                        .transition(.opacity)
                    menu
                        .frame(width: SettingsMenuView.width(in: geometry.size.width))
                        .transition(reduceMotion ? .opacity : .move(edge: .leading))
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.3), value: account.state.isMenuOpen)
        }
        .environment(\.accountMenuClosings, menuClosings)
        .onChange(of: account.state.isMenuOpen) { _, isOpen in
            if isOpen {
                pageAtMenuOpen = account.state.page
            } else if account.state.page == pageAtMenuOpen {
                menuClosings += 1
            }
        }
        // Who is signed in, as the web has it now: the account button and the menu use it.
        .task { await account.refresh() }
    }

    private var menu: some View {
        SettingsMenuView(
            state: account.state,
            onClose: { account.closeMenu() },
            onOpen: { account.open($0) },
            onBackToVaults: { account.backToVaults() },
            onLogOut: { account.askToLogOut() },
            onConfirmLogOut: { Task { await account.logOut() } },
            onCancelLogOut: { account.cancelLogOut() },
            onOpenInstanceSheet: { account.openInstanceSheet() },
            onDraftChange: { account.changeDraft($0) },
            onResetDraft: { account.resetDraft() },
            onDismissInstanceSheet: { account.dismissInstanceSheet() },
            onSaveInstance: { Task { await account.saveInstance() } },
            certificate: CertificateActions(
                onFile: { account.certificateFilePicked($0) },
                onPassphrase: { account.submitCertificatePassphrase($0) },
                onCancel: { account.cancelCertificate() },
                onRemove: { account.removeCertificate() }
            ),
            onConfirmSwitch: { url in Task { await account.switchInstance(to: url) } },
            onCancelSwitch: { account.cancelSwitch() }
        )
    }

    private var vaults: some View {
        NavigationStack(path: $path) {
            VaultsScreen(
                state: viewModel.state,
                account: account.state.badge,
                onVaultTap: { path.append(.vault(VaultDestination(id: $0))) },
                onNewVault: { newVault = makeNewVault(viewModel.state.hasVaults) },
                onRefresh: { await viewModel.load() },
                onTryAgain: { Task { await viewModel.tryAgain() } },
                onDismissRefreshMessage: { viewModel.dismissRefreshMessage() },
                onAccount: { account.openMenu() }
            )
            // Each time the list appears, also when coming back from a vault: the instance is the
            // source of truth, and a vault may have changed meanwhile.
            .task { await viewModel.load() }
            // The photos of the faces shown, once they show: again when the list changes them,
            // stopped when the list goes. Pull to refresh does not wait for them.
            .task(id: viewModel.state.faceAddresses) { await viewModel.loadAvatars() }
            .navigationDestination(for: VaultsDestination.self) { destination in
                switch destination {
                case let .vault(destination):
                    VaultRoute(
                        dashboard: makeDashboard(destination.id),
                        makePeople: { makePeople(destination.id) },
                        makeKnowledge: { makeKnowledge(destination.id) },
                        tab: destination.tab,
                        account: account.state.badge,
                        onAccount: { account.openMenu() },
                        // Another vault takes this one's place, on the same tab, so Back still leads
                        // to the list.
                        onSwitchVault: { id, tab in
                            if let next = destination.switching(to: id, on: tab) {
                                path = [.vault(next)]
                            }
                        },
                        onAllVaults: { path.removeAll() },
                        onSearch: { path.append(.search(SearchDestination(vaultID: destination.id))) },
                        tabRequest: tabRequest,
                        onOpenContact: { open(contact: $0, in: destination.id) },
                        onOpenNote: { id, title in
                            path = path.opening(NoteDestination(vaultID: destination.id, noteID: id, title: title))
                        }
                    )
                    // A new view model for each vault shown.
                    .id(destination.id)
                case let .search(search):
                    SearchRoute(viewModel: makeSearch(search.vaultID)) { vaultID, contactID in
                        open(contact: contactID, in: vaultID)
                    }
                case let .contact(contact):
                    ContactRoute(
                        viewModel: makeContact(contact.vaultID, contact.contactID),
                        onBack: { _ = path.popLast() },
                        onTab: { tab in
                            path = path.backToVault()
                            tabRequest = VaultTabRequest(tab: tab, serial: (tabRequest?.serial ?? 0) + 1)
                        },
                        onOpenContact: { open(contact: $0, in: contact.vaultID) },
                        onDeleted: { name in
                            path = path.removingContact(contact)
                            announceAfterTransition(String(format: String(localized: "vaults_contact_deleted"), name))
                        },
                        onOpenTimeline: { path = path.openingTimeline(contact) }
                    )
                    // A new view model for each contact shown.
                    .id(contact)
                case let .note(note):
                    NoteRoute(
                        viewModel: makeNote(note),
                        onBack: { _ = path.popLast() },
                        onTab: { tab in
                            path = path.backToVault()
                            tabRequest = VaultTabRequest(tab: tab, serial: (tabRequest?.serial ?? 0) + 1)
                        }
                    )
                    .id(note)
                case let .timeline(contact):
                    ContactTimelineRoute(
                        viewModel: makeTimeline(contact.vaultID, contact.contactID),
                        onBack: { _ = path.popLast() },
                        onTab: { tab in
                            path = path.backToVault()
                            tabRequest = VaultTabRequest(tab: tab, serial: (tabRequest?.serial ?? 0) + 1)
                        }
                    )
                    .id(contact)
                }
            }
        }
        .sheet(isPresented: Binding(get: { newVault != nil }, set: {
            if !$0 {
                newVault = nil
            }
        })) {
            if let newVault {
                NewVaultRoute(
                    viewModel: newVault,
                    onCreated: { vault in
                        self.newVault = nil
                        AccessibilityNotification.Announcement(
                            String(format: String(localized: "vaults_created"), vault.name)
                        ).post()
                        // The instance decides where it goes and which vault is the default.
                        Task { await viewModel.load() }
                    },
                    onClose: { self.newVault = nil }
                )
            }
        }
    }

    private func open(contact contactID: String, in vaultID: String) {
        path = path.opening(ContactDestination(vaultID: vaultID, contactID: contactID))
    }
}
