// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The account of a signed-in person, behind the account button: who they are, the settings menu
/// and the page it opens, logging out and switching instance. See `specs/017-settings-menu-profile`.
@MainActor
@Observable
final class AccountViewModel {
    private(set) var state: AccountUiState
    private let sessionManager: SessionManager
    private let instanceRepository: InstanceRepository
    private let checker: InstanceChecker
    private var certificate: CertificateEditing
    /// What was chosen for the certificate when the person confirms a switch, kept while they decide.
    private var confirmedCertificate = CertificateChoice.unchanged(name: nil)
    private let profiles: ProfileRepository

    init(
        sessionManager: SessionManager,
        instanceRepository: InstanceRepository,
        checker: InstanceChecker,
        profiles: ProfileRepository,
        certificates: any ClientCertificates
    ) {
        self.sessionManager = sessionManager
        self.instanceRepository = instanceRepository
        self.checker = checker
        certificate = CertificateEditing(certificates: certificates)
        self.profiles = profiles
        // The copy first, offline too; the session's name and address when there is none yet.
        let cached = profiles.cached()?.value
        state = AccountUiState(
            name: cached?.name ?? sessionManager.session?.name ?? "",
            instanceURL: sessionManager.session?.instance ?? instanceRepository.url,
            email: cached?.email ?? sessionManager.session?.email ?? ""
        )
        state.photo = profiles.cachedPhoto(.small)
    }

    /// Reloads who the person is, and their photo. Renews access on the way when it expired; an ended
    /// session takes the person back to the welcome screen (the session manager signs out), anything
    /// else is said here while they stay signed in.
    func refresh() async {
        do {
            let profile = try await profiles.profile()
            state.name = profile.name
            state.email = profile.email
            state.message = nil
            state.photo = await profiles.photo(.small)
        } catch {
            switch error {
            case .failed(.sessionEnded), .failed(.sessionExpired), .failed(.cancelled): break
            case let .failed(error): state.message = error
            case .notFound, .invalid: state.message = .unexpectedAnswer
            }
        }
    }

    /// Shows the profile as the repository last read it, after a settings page changed it.
    func reloadProfile() async {
        if let profile = profiles.cached()?.value {
            state.name = profile.name
            state.email = profile.email
        }
        state.photo = await profiles.photo(.small)
    }

    // MARK: The menu

    func openMenu() {
        state.isMenuOpen = true
    }

    func closeMenu() {
        state.isMenuOpen = false
    }

    /// Shows a settings page in place of the vaults, and closes the menu.
    func open(_ page: SettingsPage) {
        state.page = page
        state.isMenuOpen = false
    }

    /// Back to the vaults, where the person left them.
    func backToVaults() {
        state.page = nil
        state.isMenuOpen = false
    }

    // MARK: Logging out

    func askToLogOut() {
        state.isConfirmingLogout = true
    }

    func cancelLogOut() {
        state.isConfirmingLogout = false
    }

    func logOut() async {
        state.isConfirmingLogout = false
        await sessionManager.logOut()
    }

    // MARK: Switching instance

    func openInstanceSheet() {
        certificate.reset()
        state.sheet = InstanceSheetState(draft: state.instanceURL, certificate: certificate.saved(for: state.instanceURL))
    }

    /// A new draft clears the error. The field also reports its text when it stops being edited
    /// (disabled while checking): the same text is not a change, and keeps the error.
    func changeDraft(_ draft: String) {
        guard draft != state.sheet?.draft else { return }
        state.sheet?.draft = draft
        state.sheet?.error = nil
        editCertificate { $0.followDraft(in: &$1) }
    }

    func resetDraft() {
        changeDraft(defaultInstanceURL)
    }

    func dismissInstanceSheet() {
        certificate.reset()
        state.sheet = nil
    }

    /// Checks the new instance first: the person is only asked to confirm switching (which signs
    /// them out) when the app can work with it. The current session is untouched until then.
    func saveInstance() async {
        guard let sheet = state.sheet, !sheet.isChecking else { return }
        state.sheet?.isChecking = true
        state.sheet?.error = nil
        do {
            let description = try await checker.check(draft: sheet.draft, certificate: certificate.toCheck(sheet))
            guard state.sheet != nil else { return }
            if description.base == state.instanceURL {
                // Only the certificate changes: the session stays.
                try certificate.keep(sheet.certificate, for: description.base, current: state.instanceURL)
                certificate.reset()
            } else {
                confirmedCertificate = sheet.certificate
                state.confirmSwitchTo = description.base
            }
            state.sheet = nil
        } catch {
            guard state.sheet != nil else { return }
            state.sheet?.isChecking = false
            state.sheet?.error = error
            state.sheet?.refusals += 1
        }
    }

    func cancelSwitch() {
        state.confirmSwitchTo = nil
        certificate.reset()
    }

    /// Signs out of the current instance, then makes `url` (the confirmed one) current: the
    /// welcome screen asks to log in to it. The address is passed in rather than read from the
    /// state, since closing the alert clears it before this runs.
    func switchInstance(to url: String) async {
        state.confirmSwitchTo = nil
        // The certificate goes with the address; if it cannot be saved the welcome screen says
        // the instance requires one.
        try? certificate.keep(confirmedCertificate, for: url, current: state.instanceURL)
        certificate.reset()
        instanceRepository.setURL(url)
        await sessionManager.logOut(reason: .instanceChanged)
    }

    // MARK: Client certificate

    func certificateFilePicked(_ url: URL) {
        editCertificate { $0.filePicked(url, in: &$1) }
    }

    func submitCertificatePassphrase(_ passphrase: String) {
        editCertificate { $0.submit(passphrase, in: &$1) }
    }

    func cancelCertificate() {
        editCertificate { $0.cancel(in: &$1) }
    }

    func removeCertificate() {
        let current = state.instanceURL
        editCertificate { $0.remove(in: &$1, current: current) }
    }

    private func editCertificate(_ edit: (inout CertificateEditing, inout InstanceSheetState) -> Void) {
        guard var sheet = state.sheet else { return }
        edit(&certificate, &sheet)
        state.sheet = sheet
    }
}
