// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UniformTypeIdentifiers

/// What the client certificate row reports: the file picked, the passphrase typed, giving up, and
/// removing the certificate. One value for the sheet, whichever screen shows it.
struct CertificateActions {
    let onFile: (URL) -> Void
    let onPassphrase: (String) -> Void
    let onCancel: () -> Void
    let onRemove: () -> Void

    /// For previews: a sheet that does nothing.
    static var inert: CertificateActions {
        CertificateActions(
            onFile: { _ in /* previews do nothing */ },
            onPassphrase: { _ in /* previews do nothing */ },
            onCancel: { /* previews do nothing */ },
            onRemove: { /* previews do nothing */ }
        )
    }
}

/// The optional client certificate of an instance behind a proxy that asks for one: what is chosen,
/// how to choose or remove it, and the passphrase of a file just picked. Stateless but for the
/// passphrase being typed and the file picker being open.
struct CertificateRow: View {
    let choice: CertificateChoice
    /// Counts the refusals of the sheet, so a second wrong passphrase is announced like the first.
    let attempts: Int
    let isDisabled: Bool
    let actions: CertificateActions

    @State private var isImporting = false
    @State private var passphrase = ""
    @FocusState private var isPassphraseFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("instance_certificate_label")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            switch choice {
            case let .askingPassphrase(file, error):
                passphraseStep(file: file, error: error)
            case let .chosen(name):
                chosen(name: name)
            case let .unchanged(name):
                if let name {
                    chosen(name: name)
                } else {
                    none
                }
            case .removed:
                none
            }
            Text("instance_certificate_help")
                .font(.footnote)
                .foregroundStyle(Color.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pkcs12]) { result in
            if case let .success(url) = result {
                passphrase = ""
                actions.onFile(url)
            }
        }
        .onChange(of: choice) { old, new in
            switch new {
            case let .askingPassphrase(_, error):
                isPassphraseFocused = error == nil
            case .chosen:
                AccessibilityNotification.Announcement(String(localized: "instance_certificate_added")).post()
            case .removed:
                AccessibilityNotification.Announcement(String(localized: "instance_certificate_removed")).post()
            case .unchanged:
                if case .chosen = old {
                    AccessibilityNotification.Announcement(String(localized: "instance_certificate_removed")).post()
                }
            }
        }
        .onChange(of: attempts) {
            if case let .askingPassphrase(_, error?) = choice {
                AccessibilityNotification.Announcement(String(localized: error.message)).post()
            }
        }
    }

    private var none: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("instance_certificate_none")
                .font(.body)
                .foregroundStyle(Color.ink)
            chooseButton("instance_certificate_choose")
        }
    }

    private func chosen(name: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(name)
            } icon: {
                Image(systemName: "checkmark.seal")
            }
            .font(.body)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    chooseButton("instance_certificate_choose_other")
                    removeButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    chooseButton("instance_certificate_choose_other")
                    removeButton
                }
            }
        }
    }

    private func chooseButton(_ title: LocalizedStringKey) -> some View {
        Button(title) { isImporting = true }
            .buttonStyle(OutlinedButtonStyle())
            .disabled(isDisabled)
    }

    private var removeButton: some View {
        Button("instance_certificate_remove", action: actions.onRemove)
            .buttonStyle(TextButtonStyle())
            .disabled(isDisabled)
    }

    private func passphraseStep(file: String, error: CertificateImportError?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(file)
            } icon: {
                Image(systemName: "doc")
            }
            .font(.body)
            .foregroundStyle(Color.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            // Visible label; VoiceOver reads it as the field's own label instead.
            Text("instance_certificate_passphrase")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ink)
                .accessibilityHidden(true)
            SecureField(
                "instance_certificate_passphrase",
                text: $passphrase,
                prompt: Text("instance_certificate_passphrase_prompt").foregroundStyle(Color.muted)
            )
            .monicaField(hasError: error != nil)
            .textContentType(.password)
            .focused($isPassphraseFocused)
            .submitLabel(.done)
            .onSubmit { actions.onPassphrase(passphrase) }
            .accessibilityLabel(Text("instance_certificate_passphrase"))
            if let error {
                ErrorText(message: String(localized: error.message))
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    addButton
                    cancelButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    addButton
                    cancelButton
                }
            }
        }
    }

    private var addButton: some View {
        Button("instance_certificate_add") { actions.onPassphrase(passphrase) }
            .buttonStyle(PrimaryButtonStyle())
    }

    private var cancelButton: some View {
        Button("instance_certificate_cancel", action: actions.onCancel)
            .buttonStyle(TextButtonStyle())
    }
}

extension CertificateImportError {
    var message: LocalizedStringResource {
        switch self {
        case .wrongPassphrase: "instance_certificate_wrong_passphrase"
        case .notACertificate: "instance_certificate_not_a_certificate"
        }
    }
}
