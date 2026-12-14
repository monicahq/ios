// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import Observation

/// The welcome screen's state: the instance, the sheet that changes it, and logging in or signing
/// up through the instance's own pages.
@MainActor
@Observable
final class WelcomeViewModel {
    private(set) var state: WelcomeUiState
    private let instanceRepository: InstanceRepository
    private let checker: InstanceChecker
    private let sessionManager: SessionManager
    private var certificate: CertificateEditing
    /// The session generation whose end was already explained, so it is said once.
    private var explainedGeneration: Int?

    init(
        instanceRepository: InstanceRepository,
        checker: InstanceChecker,
        sessionManager: SessionManager,
        certificates: any ClientCertificates
    ) {
        self.instanceRepository = instanceRepository
        self.checker = checker
        self.sessionManager = sessionManager
        certificate = CertificateEditing(certificates: certificates)
        state = WelcomeUiState(instanceURL: instanceRepository.url)
        requireUsableAddress()
    }

    /// Called each time the screen appears: picks up an instance changed from the home, and says
    /// why the person was signed out when the session ended on its own.
    func appeared() {
        if state.instanceURL != instanceRepository.url {
            state = WelcomeUiState(instanceURL: instanceRepository.url)
        }
        guard explainedGeneration != sessionManager.generation,
              case let .signedOut(reason) = sessionManager.state
        else { return }
        explainedGeneration = sessionManager.generation
        switch reason {
        case .expired: state.signIn = .failed(.sessionExpired)
        case .ended: state.signIn = .failed(.sessionEnded)
        case .accountDeleted: state.signIn = .failed(.accountDeleted)
        case .loggedOut, .instanceChanged, nil: break
        }
    }

    // MARK: Logging in and signing up

    func logIn() async {
        await start(isSignUp: false)
    }

    func signUp() async {
        await start(isSignUp: true)
    }

    /// Checks the instance (it may have changed since it was saved), then hands the page to open
    /// to the screen.
    private func start(isSignUp: Bool) async {
        guard !state.signIn.isBusy, state.sheet == nil else { return }
        state.signIn = .checking
        do {
            let description = try await checker.check(draft: state.instanceURL)
            if isSignUp, !description.registrationEnabled {
                state.signIn = .failed(.registrationClosed)
                return
            }
            state.signIn = try .browsing(sessionManager.startSignIn(description, isSignUp: isSignUp))
        } catch {
            state.signIn = .failed(error)
        }
    }

    /// The browser sheet closed with an answer, or iOS opened the app with one (the link of a
    /// confirmation email).
    func callbackReceived(_ url: URL) async {
        state.signIn = .signingIn
        do {
            try await sessionManager.complete(callback: url, currentInstance: state.instanceURL)
            state.signIn = .idle
        } catch {
            state.signIn = .failed(error)
        }
    }

    /// The person closed the browser sheet. After a sign up, they may be off to read the
    /// confirmation email, whose link still completes the attempt.
    func browserCancelled() {
        state.signIn = .failed(sessionManager.pendingSignInIsSignUp ? .signUpUnfinished : .cancelled)
    }

    /// The browser sheet could not open or failed on its own.
    func browserFailed() {
        state.signIn = .failed(.signInFailed)
    }

    // MARK: Instance sheet

    func openInstanceSheet() {
        guard !state.signIn.isBusy else { return }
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

    /// Puts the default address in the field. Nothing is saved until `saveInstance()`.
    func resetDraft() {
        changeDraft(defaultInstanceURL)
    }

    func dismissInstanceSheet() {
        certificate.reset()
        state.sheet = nil
        requireUsableAddress()
    }

    /// Checks the instance at the draft address and saves it only if the app can work with it;
    /// otherwise keeps the sheet open with the reason. The saved instance is untouched meanwhile.
    func saveInstance() async {
        guard let sheet = state.sheet, !sheet.isChecking else { return }
        state.sheet?.isChecking = true
        state.sheet?.error = nil
        do {
            let description = try await checker.check(draft: sheet.draft, certificate: certificate.toCheck(sheet))
            // Closed while checking: the person changed their mind.
            guard state.sheet != nil else { return }
            try certificate.keep(sheet.certificate, for: description.base, current: state.instanceURL)
            if description.base != state.instanceURL {
                sessionManager.forgetPendingSignIn()
            }
            instanceRepository.setURL(description.base)
            certificate.reset()
            state = WelcomeUiState(instanceURL: description.base)
        } catch {
            guard state.sheet != nil else { return }
            state.sheet?.isChecking = false
            state.sheet?.error = error
            state.sheet?.refusals += 1
        }
    }

    // MARK: Client certificate

    /// The person picked a certificate file: its passphrase is asked next.
    func certificateFilePicked(_ url: URL) {
        editCertificate { $0.filePicked(url, in: &$1) }
    }

    /// Opens the picked file with the passphrase typed. Nothing is kept if it fails.
    func submitCertificatePassphrase(_ passphrase: String) {
        editCertificate { $0.submit(passphrase, in: &$1) }
    }

    /// The person gave up choosing: the sheet shows what it showed before.
    func cancelCertificate() {
        editCertificate { $0.cancel(in: &$1) }
    }

    /// Drops the chosen certificate, or marks the saved one to be erased when saving.
    func removeCertificate() {
        let current = state.instanceURL
        editCertificate { $0.remove(in: &$1, current: current) }
    }

    private func editCertificate(_ edit: (inout CertificateEditing, inout InstanceSheetState) -> Void) {
        guard var sheet = state.sheet else { return }
        edit(&certificate, &sheet)
        state.sheet = sheet
    }

    /// An address saved by an earlier version may be plain `http`, which this build refuses: the
    /// sheet opens on it, saying why, until it is corrected.
    private func requireUsableAddress() {
        if case let .failure(error) = normalizeInstanceURL(state.instanceURL, allowsHTTP: checker.allowsHTTP) {
            state.sheet = InstanceSheetState(draft: state.instanceURL, error: error)
        }
    }
}
