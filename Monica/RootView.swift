// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The app's root: the welcome screen while signed out, the list of vaults once signed in. Also where iOS
/// hands the app its return address (the link of a confirmation email opened in Safari), and
/// where a logout the instance missed is retried.
struct RootView: View {
    let sessionManager: SessionManager
    let welcome: WelcomeViewModel
    let vaultRepository: VaultRepository
    let avatarRepository: AvatarRepository
    let dashboardRepository: DashboardRepository
    let contactRepository: ContactRepository
    let searchRepository: SearchRepository
    let contactPageRepository: ContactPageRepository
    let contactFileRepository: ContactFileRepository
    let knowledgeRepository: KnowledgeRepository
    let makeAccount: () -> AccountViewModel
    let makeProfile: () -> ProfileViewModel
    let makePreferences: () -> PreferencesViewModel
    let makeLogs: () -> LogsViewModel
    let makeEmails: () -> EmailsViewModel
    let makeEmail: (EmailSent) -> EmailViewModel

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch sessionManager.state {
            case .signedIn:
                VaultsRoute(
                    viewModel: VaultsViewModel(repository: vaultRepository, avatars: avatarRepository),
                    account: makeAccount(),
                    makeDashboard: { [vaultRepository, dashboardRepository, avatarRepository] in
                        DashboardViewModel(id: $0, vaults: vaultRepository, dashboard: dashboardRepository, avatars: avatarRepository)
                    },
                    makePeople: { [vaultRepository, contactRepository, avatarRepository] in
                        PeopleViewModel(id: $0, vaults: vaultRepository, contacts: contactRepository, avatars: avatarRepository)
                    },
                    makeKnowledge: { [vaultRepository, knowledgeRepository] in
                        KnowledgeViewModel(id: $0, vaults: vaultRepository, knowledge: knowledgeRepository)
                    },
                    makeSearch: { [searchRepository, contactRepository, vaultRepository] in
                        SearchViewModel(vaultID: $0, search: searchRepository, contacts: contactRepository, vaults: vaultRepository)
                    },
                    makeContact: { [contactPageRepository, avatarRepository, contactFileRepository, searchRepository] in
                        ContactViewModel(
                            vaultID: $0,
                            contactID: $1,
                            repository: contactPageRepository,
                            avatars: avatarRepository,
                            files: contactFileRepository,
                            search: searchRepository
                        )
                    },
                    makeTimeline: { [contactPageRepository] in
                        ContactTimelineViewModel(vaultID: $0, contactID: $1, repository: contactPageRepository)
                    },
                    makeNote: { [knowledgeRepository] in
                        NoteViewModel(vaultID: $0.vaultID, noteID: $0.noteID, title: $0.title, knowledge: knowledgeRepository)
                    },
                    makeNewVault: { [vaultRepository] in NewVaultViewModel(offersDefault: $0, repository: vaultRepository) },
                    makeProfile: makeProfile,
                    makePreferences: makePreferences,
                    makeLogs: makeLogs,
                    makeEmails: makeEmails,
                    makeEmail: makeEmail
                )
            case .signedOut:
                WelcomeRoute(viewModel: welcome)
            }
        }
        .onOpenURL { url in
            Task { await welcome.callbackReceived(url) }
        }
        .task { await sessionManager.retryPendingRevocation() }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                Task { await sessionManager.retryPendingRevocation() }
            }
        }
    }
}
