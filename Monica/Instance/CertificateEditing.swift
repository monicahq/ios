// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What both instance sheets (the welcome screen's and the settings menu's) do about the client
/// certificate: pick a file, open it with its passphrase, remove it, follow the address being
/// typed, and decide at save time what is kept. The sheet's state holds what is shown; this holds
/// what must not be shown (the opened certificate, the picked file).
@MainActor
struct CertificateEditing {
    let certificates: any ClientCertificates
    private(set) var pending: PendingCertificate?
    private var pickedFile: Data?
    private var choiceBeforePicking = CertificateChoice.unchanged(name: nil)

    init(certificates: any ClientCertificates) {
        self.certificates = certificates
    }

    /// What a sheet opened on `address` shows.
    func saved(for address: String) -> CertificateChoice {
        .unchanged(name: certificates.name(for: address))
    }

    /// The sheet opened or closed: nothing opened or picked before is kept.
    mutating func reset() {
        pending = nil
        pickedFile = nil
    }

    /// The person picked a certificate file: its passphrase is asked next.
    mutating func filePicked(_ url: URL, in sheet: inout InstanceSheetState) {
        guard sheet.showsCertificate, !sheet.isChecking else { return }
        if !sheet.certificate.isAskingPassphrase {
            choiceBeforePicking = sheet.certificate
        }
        pickedFile = readPickedFile(url)
        sheet.certificate = .askingPassphrase(file: url.lastPathComponent, error: pickedFile == nil ? .notACertificate : nil)
    }

    /// Opens the picked file with the passphrase typed. Nothing is kept if it fails.
    mutating func submit(_ passphrase: String, in sheet: inout InstanceSheetState) {
        guard let pickedFile, case let .askingPassphrase(file, _) = sheet.certificate else { return }
        do {
            let opened = try certificates.open(pickedFile, passphrase: passphrase)
            pending = opened
            self.pickedFile = nil
            sheet.certificate = .chosen(name: opened.name)
        } catch {
            sheet.certificate = .askingPassphrase(file: file, error: error)
            sheet.refusals += 1
        }
    }

    /// The person gave up choosing: the sheet shows what it showed before.
    mutating func cancel(in sheet: inout InstanceSheetState) {
        pickedFile = nil
        sheet.certificate = choiceBeforePicking
        followDraft(in: &sheet)
    }

    /// Drops the chosen certificate, or marks the saved one to be erased when saving.
    /// `current` is the instance the app is on.
    mutating func remove(in sheet: inout InstanceSheetState, current: String) {
        guard !sheet.isChecking else { return }
        switch sheet.certificate {
        case .chosen:
            pending = nil
            sheet.certificate = saved(for: current)
            followDraft(in: &sheet)
        case .unchanged(name: .some):
            sheet.certificate = .removed
        case .unchanged(name: nil), .askingPassphrase, .removed:
            break
        }
    }

    /// The address being typed decides whether the row exists, and what is saved for it: a
    /// certificate chosen for one address never goes to the hosted service (it is dropped), and
    /// an unchanged row shows what is saved for the address typed, which is nothing for another one.
    mutating func followDraft(in sheet: inout InstanceSheetState) {
        guard sheet.showsCertificate else {
            reset()
            sheet.certificate = .unchanged(name: nil)
            return
        }
        if case .unchanged = sheet.certificate, case let .success(address) = normalizeInstanceURL(sheet.draft, allowsHTTP: true) {
            sheet.certificate = saved(for: address)
        }
    }

    /// What the check presents: the new certificate, none when it is removed, else the saved one.
    func toCheck(_ sheet: InstanceSheetState) -> (any CertificateSource)? {
        switch sheet.certificate {
        case .chosen: pending
        case .removed: NoCertificate()
        case .unchanged, .askingPassphrase: nil
        }
    }

    /// Once the instance accepted `base`: saves the chosen certificate with it, erases the removed
    /// one, and erases the one of an instance the person leaves (`current` is where the app is).
    func keep(_ choice: CertificateChoice, for base: String, current: String) throws(AuthError) {
        switch choice {
        case .chosen:
            guard let pending else { return }
            do {
                try certificates.save(pending, for: base)
            } catch {
                throw .certificateUnavailable
            }
        case .removed:
            certificates.erase()
        case .unchanged, .askingPassphrase:
            if base != current {
                certificates.erase()
            }
        }
    }
}
