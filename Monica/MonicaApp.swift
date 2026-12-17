// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

@main
struct MonicaApp: App {
    @State private var sessionManager: SessionManager
    @State private var welcome: WelcomeViewModel
    private let instanceRepository: InstanceRepository
    private let checker: InstanceChecker
    private let certificates: KeychainClientCertificates
    private let vaultRepository: VaultRepository
    private let avatarRepository: AvatarRepository
    private let dashboardRepository: DashboardRepository
    private let contactRepository: ContactRepository
    private let searchRepository: SearchRepository
    private let contactPageRepository: ContactPageRepository
    private let contactFileRepository: ContactFileRepository
    private let profileRepository: ProfileRepository
    private let logsRepository: AccountLogsRepository
    private let knowledgeRepository: KnowledgeRepository

    init() {
        let defaults = UserDefaults.standard
        let keychain = KeychainSecretStore(service: "com.monicahq.ios.auth")
        let certificates = KeychainClientCertificates(store: keychain)
        keychain.wipeIfFreshInstall(defaults: defaults, certificates: certificates)
        let configuration = URLSessionConfiguration.ephemeral
        let instanceRepository = InstanceRepository(defaults: defaults)
        let checker = InstanceChecker(
            configuration: configuration,
            certificates: certificates,
            appVersion: appVersion,
            allowsHTTP: allowsHTTPInstances
        )
        let offlineCopy = OfflineCopy(
            directory: URL.applicationSupportDirectory.appending(path: "OfflineCopy", directoryHint: .isDirectory),
            isProtectedDataAvailable: { UIApplication.shared.isProtectedDataAvailable }
        )
        let sessionManager = SessionManager(
            store: keychain,
            configuration: configuration,
            certificates: certificates,
            deviceName: Self.deviceName(),
            offlineCopy: offlineCopy
        )
        self.instanceRepository = instanceRepository
        self.checker = checker
        self.certificates = certificates
        vaultRepository = VaultRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        avatarRepository = AvatarRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        dashboardRepository = DashboardRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        contactRepository = ContactRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        searchRepository = SearchRepository(sessionManager: sessionManager)
        contactPageRepository = ContactPageRepository(
            sessionManager: sessionManager, offlineCopy: offlineCopy, contacts: contactRepository, dashboard: dashboardRepository
        )
        contactFileRepository = ContactFileRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        profileRepository = ProfileRepository(sessionManager: sessionManager, offlineCopy: offlineCopy, avatars: avatarRepository)
        logsRepository = AccountLogsRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        knowledgeRepository = KnowledgeRepository(sessionManager: sessionManager, offlineCopy: offlineCopy)
        _sessionManager = State(initialValue: sessionManager)
        _welcome = State(initialValue: WelcomeViewModel(
            instanceRepository: instanceRepository,
            checker: checker,
            sessionManager: sessionManager,
            certificates: certificates
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                sessionManager: sessionManager,
                welcome: welcome,
                vaultRepository: vaultRepository,
                avatarRepository: avatarRepository,
                dashboardRepository: dashboardRepository,
                contactRepository: contactRepository,
                searchRepository: searchRepository,
                contactPageRepository: contactPageRepository,
                contactFileRepository: contactFileRepository,
                knowledgeRepository: knowledgeRepository,
                makeAccount: { [sessionManager, instanceRepository, checker, profileRepository, certificates] in
                    AccountViewModel(
                        sessionManager: sessionManager, instanceRepository: instanceRepository, checker: checker,
                        profiles: profileRepository, certificates: certificates
                    )
                },
                makeProfile: { [profileRepository] in ProfileViewModel(repository: profileRepository) },
                makePreferences: { [profileRepository] in PreferencesViewModel(repository: profileRepository) },
                makeLogs: { [logsRepository] in LogsViewModel(repository: logsRepository) },
                makeEmails: { [logsRepository] in EmailsViewModel(repository: logsRepository) },
                makeEmail: { [logsRepository] in EmailViewModel(email: $0, repository: logsRepository) }
            )
        }
    }

    /// How the phone is named in the "Mobile apps" list of the web's security settings. iOS no
    /// longer gives apps the name the person chose, so the model and the system version say which
    /// device it is.
    private static func deviceName() -> String {
        "\(UIDevice.current.model) · iOS \(UIDevice.current.systemVersion)"
    }
}
