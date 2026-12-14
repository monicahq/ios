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
    private let certificates: any ClientCertificates
    /// The certificate just opened, until it is saved with the address or dropped.
    private var pendingCertificate: PendingCertificate?
    /// The picked file, until its passphrase opens it, and what the sheet showed before.
    private var pickedFile: Data?
    private var choiceBeforePicking = CertificateChoice.unchanged(name: nil)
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
        self.certificates = certificates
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
        pendingCertificate = nil
        pickedFile = nil
        state.sheet = InstanceSheetState(draft: state.instanceURL, certificate: savedChoice(for: state.instanceURL))
    }

    /// A new draft clears the error. The field also reports its text when it stops being edited
    /// (disabled while checking): the same text is not a change, and keeps the error.
    func changeDraft(_ draft: String) {
        guard draft != state.sheet?.draft else { return }
        state.sheet?.draft = draft
        state.sheet?.error = nil
        followDraftWithCertificate()
    }

    /// Puts the default address in the field. Nothing is saved until `saveInstance()`.
    func resetDraft() {
        changeDraft(defaultInstanceURL)
    }

    func dismissInstanceSheet() {
        pendingCertificate = nil
        pickedFile = nil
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
            let description = try await checker.check(draft: sheet.draft, certificate: certificateToCheck(sheet))
            // Closed while checking: the person changed their mind.
            guard state.sheet != nil else { return }
            try keepCertificate(of: sheet, for: description.base)
            if description.base != state.instanceURL {
                sessionManager.forgetPendingSignIn()
            }
            instanceRepository.setURL(description.base)
            pendingCertificate = nil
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
        guard let sheet = state.sheet, sheet.showsCertificate, !sheet.isChecking else { return }
        if !sheet.certificate.isAskingPassphrase {
            choiceBeforePicking = sheet.certificate
        }
        pickedFile = readPickedFile(url)
        state.sheet?.certificate = .askingPassphrase(
            file: url.lastPathComponent, error: pickedFile == nil ? .notACertificate : nil
        )
    }

    /// Opens the picked file with the passphrase typed. Nothing is kept if it fails.
    func submitCertificatePassphrase(_ passphrase: String) {
        guard let pickedFile, case let .askingPassphrase(file, _) = state.sheet?.certificate else { return }
        do {
            let opened = try certificates.open(pickedFile, passphrase: passphrase)
            pendingCertificate = opened
            self.pickedFile = nil
            state.sheet?.certificate = .chosen(name: opened.name)
        } catch {
            state.sheet?.certificate = .askingPassphrase(file: file, error: error)
            state.sheet?.refusals += 1
        }
    }

    /// The person gave up choosing: the sheet shows what it showed before.
    func cancelCertificate() {
        pickedFile = nil
        state.sheet?.certificate = choiceBeforePicking
        followDraftWithCertificate()
    }

    /// Drops the chosen certificate, or marks the saved one to be erased when saving.
    func removeCertificate() {
        guard let sheet = state.sheet, !sheet.isChecking else { return }
        switch sheet.certificate {
        case .chosen:
            pendingCertificate = nil
            let saved = savedChoice(for: state.instanceURL)
            state.sheet?.certificate = saved
            followDraftWithCertificate()
        case .unchanged(name: .some):
            state.sheet?.certificate = .removed
        case .unchanged(name: nil), .askingPassphrase, .removed:
            break
        }
    }

    /// What the sheet shows for `address` when nothing was done to the certificate.
    private func savedChoice(for address: String) -> CertificateChoice {
        .unchanged(name: certificates.name(for: address))
    }

    /// The address being typed decides whether the row exists, and what is saved for it: a
    /// certificate chosen for one address never goes to the hosted service (it is dropped), and
    /// an unchanged row shows what is saved for the address typed, which is nothing for another one.
    private func followDraftWithCertificate() {
        guard let sheet = state.sheet else { return }
        guard sheet.showsCertificate else {
            pendingCertificate = nil
            pickedFile = nil
            state.sheet?.certificate = .unchanged(name: nil)
            return
        }
        if case .unchanged = sheet.certificate,
           case let .success(address) = normalizeInstanceURL(sheet.draft, allowsHTTP: checker.allowsHTTP)
        {
            state.sheet?.certificate = savedChoice(for: address)
        }
    }

    /// What the check presents: the new certificate, none when it is removed, else the saved one.
    private func certificateToCheck(_ sheet: InstanceSheetState) -> (any CertificateSource)? {
        switch sheet.certificate {
        case .chosen: pendingCertificate
        case .removed: NoCertificate()
        case .unchanged, .askingPassphrase: nil
        }
    }

    /// Once the instance accepted the address: saves the chosen certificate with it, erases the
    /// removed one, and erases the one of an instance the person leaves.
    private func keepCertificate(of sheet: InstanceSheetState, for base: String) throws(AuthError) {
        switch sheet.certificate {
        case .chosen:
            guard let pendingCertificate else { return }
            do {
                try certificates.save(pendingCertificate, for: base)
            } catch {
                throw .certificateUnavailable
            }
        case .removed:
            certificates.erase()
        case .unchanged, .askingPassphrase:
            if base != state.instanceURL {
                certificates.erase()
            }
        }
    }

    /// An address saved by an earlier version may be plain `http`, which this build refuses: the
    /// sheet opens on it, saying why, until it is corrected.
    private func requireUsableAddress() {
        if case let .failure(error) = normalizeInstanceURL(state.instanceURL, allowsHTTP: checker.allowsHTTP) {
            state.sheet = InstanceSheetState(draft: state.instanceURL, error: error)
        }
    }
}
