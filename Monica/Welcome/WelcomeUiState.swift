// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What the instance sheet shows while it is open.
struct InstanceSheetState: Equatable {
    /// What the address field shows.
    var draft: String
    /// True while the instance at the draft address is being checked, before it is saved.
    var isChecking = false
    /// Why the draft was refused, until it changes.
    var error: AuthError?
    /// How many times saving was refused while the sheet is open. Each refusal is announced to
    /// VoiceOver, even when the same error was already shown.
    var refusals = 0
    /// The client certificate: the saved one, or what the person is doing with it.
    var certificate = CertificateChoice.unchanged(name: nil)

    /// Whether the sheet offers a client certificate for this address.
    var showsCertificate: Bool {
        showsCertificateChoice(draft)
    }
}

/// What the instance sheet shows about the client certificate, and what saving will do with it.
enum CertificateChoice: Equatable {
    /// What is saved for the address (`nil`: none). Saving leaves it as it is.
    case unchanged(name: String?)
    /// A file was picked and its passphrase is asked, after a refusal with its reason.
    case askingPassphrase(file: String, error: CertificateImportError?)
    /// Opened and ready: saved with the address once the instance accepts it.
    case chosen(name: String)
    /// The saved one is erased when the sheet is saved.
    case removed

    var isAskingPassphrase: Bool {
        if case .askingPassphrase = self {
            true
        } else {
            false
        }
    }
}

/// Where logging in or signing up stands.
enum SignInProgress: Equatable {
    case idle
    /// Checking the instance before opening its page.
    case checking
    /// The browser sheet shows this page; the screen opens it and reports how it closed.
    case browsing(URL)
    /// Back from the browser: exchanging the answer for a session.
    case signingIn
    case failed(AuthError)

    var isBusy: Bool {
        switch self {
        case .checking, .browsing, .signingIn: true
        case .idle, .failed: false
        }
    }
}

/// Everything the welcome screen shows. `sheet` is nil when the instance sheet is closed.
struct WelcomeUiState: Equatable {
    var instanceURL: String
    var sheet: InstanceSheetState?
    var signIn: SignInProgress = .idle
}
