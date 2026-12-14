// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// Everything that can go wrong while checking an instance, signing in or using a session, as the
/// person is told about it. Each case has one message in the String Catalog; the system's own
/// error descriptions are never shown or logged, since they can be technical or carry addresses.
enum AuthError: Error, Equatable {
    case invalidAddress
    case httpsRequired
    case unreachable
    case timeout
    case certificate
    /// The instance asks for a client certificate and none is chosen.
    case certificateRequired
    /// The instance did not accept the client certificate that was chosen.
    case certificateRejected
    /// The chosen client certificate can no longer be read on this phone.
    case certificateUnavailable
    case moved
    case notMonica
    case monicaTooOld
    case appTooOld
    case noAppSignIn
    case registrationClosed
    case cancelled
    case signUpUnfinished
    case denied
    case signInFailed
    case signInExpired
    case sessionExpired
    case sessionEnded
    /// Not a failure: the person deleted their account, as the welcome screen then says.
    case accountDeleted
    case notAllowed
    /// The instance answered that it cannot answer for a moment (HTTP 503): maintenance, or a
    /// service it needs, such as its search engine, is down.
    case unavailable
    /// The instance refused because of too many attempts in a short time (HTTP 429), as it does for
    /// requests carrying a password.
    case tooManyAttempts
    case unexpectedAnswer

    /// What the person reads, with the next step.
    var message: LocalizedStringResource {
        switch self {
        case .invalidAddress: "auth_error_invalid_address"
        case .httpsRequired: "auth_error_https_required"
        case .unreachable: "auth_error_unreachable"
        case .timeout: "auth_error_timeout"
        case .certificate: "auth_error_certificate"
        case .certificateRequired: "auth_error_certificate_required"
        case .certificateRejected: "auth_error_certificate_rejected"
        case .certificateUnavailable: "auth_error_certificate_unavailable"
        case .moved: "auth_error_moved"
        case .notMonica: "auth_error_not_monica"
        case .monicaTooOld: "auth_error_monica_too_old"
        case .appTooOld: "auth_error_app_too_old"
        case .noAppSignIn: "auth_error_no_app_sign_in"
        case .registrationClosed: "auth_error_registration_closed"
        case .cancelled: "auth_error_cancelled"
        case .signUpUnfinished: "auth_error_sign_up_unfinished"
        case .denied: "auth_error_denied"
        case .signInFailed: "auth_error_sign_in_failed"
        case .signInExpired: "auth_error_sign_in_expired"
        case .sessionExpired: "auth_error_session_expired"
        case .sessionEnded: "auth_error_session_revoked"
        case .accountDeleted: "auth_account_deleted"
        case .notAllowed: "auth_error_not_allowed"
        case .unavailable: "auth_error_unavailable"
        case .tooManyAttempts: "auth_error_too_many_attempts"
        case .unexpectedAnswer: "auth_error_server"
        }
    }

    /// True when the instance could not be reached at all, or its proxy refused the client
    /// certificate: the session is kept and the request can be tried again later.
    var isNetwork: Bool {
        [.unreachable, .timeout, .certificateRequired, .certificateRejected, .certificateUnavailable].contains(self)
    }

    /// The error a failed request stands for. Network failures keep their kind; anything else
    /// (cancelled tasks aside) is an answer the app did not expect.
    init(_ error: any Error) {
        if let error = error as? AuthError {
            self = error
            return
        }
        guard let error = error as? URLError else {
            self = .unexpectedAnswer
            return
        }
        switch error.code {
        case .timedOut:
            self = .timeout
        case .cannotFindHost, .cannotConnectToHost, .notConnectedToInternet, .networkConnectionLost,
             .dnsLookupFailed, .internationalRoamingOff, .dataNotAllowed, .callIsActive:
            self = .unreachable
        case .clientCertificateRequired:
            self = .certificateRequired
        case .clientCertificateRejected:
            self = .certificateRejected
        case .serverCertificateHasBadDate, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot,
             .serverCertificateNotYetValid, .secureConnectionFailed, .appTransportSecurityRequiresSecureConnection:
            self = .certificate
        case .cancelled:
            self = .cancelled
        default:
            self = .unexpectedAnswer
        }
    }
}
