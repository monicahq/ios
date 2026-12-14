// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct WelcomeViewModelCertificateInstanceTests {
    private let harness = Harness()
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)

    private func viewModel() -> WelcomeViewModel {
        WelcomeViewModel(
            instanceRepository: harness.repository, checker: harness.checker, sessionManager: harness.sessionManager,
            certificates: harness.certificates
        )
    }

    private func file(_ data: Data = TestCertificate.a, named name: String = "client.p12") throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: name)
        try data.write(to: url)
        return url
    }

    /// An open sheet with a certificate chosen for `monica`'s address.
    private func chooseCertificate(_ viewModel: WelcomeViewModel, data: Data = TestCertificate.a) throws {
        viewModel.openInstanceSheet()
        try viewModel.certificateFilePicked(file(data))
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)
    }

    private func saved(_: FakeMonica) throws -> PendingCertificate {
        try harness.certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase)
    }

    // MARK: One instance only (User Story 4)

    @Test func `switching to another address erases the certificate of the previous one`() async throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let other = FakeMonica()
        let viewModel = viewModel()
        viewModel.openInstanceSheet()

        viewModel.changeDraft(other.host)
        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
        await viewModel.saveInstance()

        #expect(harness.certificates.name(for: harness.monica.base) == nil)
        #expect(harness.certificates.eraseCount == 1)
        viewModel.openInstanceSheet()
        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }

    @Test func `typing the saved address back shows its certificate again`() throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft("other.example.com")

        viewModel.changeDraft(harness.monica.host)

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: TestCertificate.aName))
    }

    @Test func `saving the same address keeps the certificate`() async throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let viewModel = viewModel()
        viewModel.openInstanceSheet()

        await viewModel.saveInstance()

        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)
        #expect(harness.certificates.eraseCount == 0)
    }

    @Test func `resetting to the default instance hides the row and drops a chosen certificate`() throws {
        let viewModel = viewModel()
        try chooseCertificate(viewModel, data: TestCertificate.b)

        viewModel.resetDraft()

        #expect(viewModel.state.sheet?.showsCertificate == false)
        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }

    @Test func `saving the default instance erases the certificate of the previous one and saves none`() async throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        _ = FakeMonica(host: "app.monicahq.com")
        let viewModel = viewModel()
        try chooseCertificate(viewModel, data: TestCertificate.b)
        viewModel.resetDraft()

        await viewModel.saveInstance()

        #expect(viewModel.state.instanceURL == defaultInstanceURL)
        #expect(harness.certificates.saveCount == 1)
        #expect(harness.certificates.name(for: defaultInstanceURL) == nil)
        #expect(harness.certificates.name(for: harness.monica.base) == nil)
    }

    @Test func `signing out keeps the certificate of the instance`() async throws {
        try await harness.signIn()
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)

        await harness.sessionManager.logOut()

        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)
        #expect(harness.certificates.eraseCount == 0)
    }
}
