// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

@MainActor
struct WelcomeViewModelCertificateTests {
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

    // MARK: The row

    @Test func `the row is offered for a self-hosted address and hidden for the hosted service`() {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        #expect(viewModel.state.sheet?.showsCertificate == true)

        viewModel.changeDraft("app.monicahq.com")
        #expect(viewModel.state.sheet?.showsCertificate == false)

        viewModel.changeDraft("monica.example.com")
        #expect(viewModel.state.sheet?.showsCertificate == true)
    }

    @Test func `the row says none until a certificate is chosen`() {
        let viewModel = viewModel()

        viewModel.openInstanceSheet()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }

    // MARK: Choosing

    @Test func `a picked file asks its passphrase, and the right one chooses the certificate`() throws {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()

        try viewModel.certificateFilePicked(file())
        #expect(viewModel.state.sheet?.certificate == .askingPassphrase(file: "client.p12", error: nil))

        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)
        #expect(viewModel.state.sheet?.certificate == .chosen(name: TestCertificate.aName))
        #expect(harness.certificates.saveCount == 0)
    }

    @Test func `a wrong passphrase keeps asking, with the reason, and keeps nothing`() throws {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        try viewModel.certificateFilePicked(file())

        viewModel.submitCertificatePassphrase("nope")

        #expect(viewModel.state.sheet?.certificate == .askingPassphrase(file: "client.p12", error: .wrongPassphrase))
        #expect(viewModel.state.sheet?.refusals == 1)
        viewModel.submitCertificatePassphrase("still nope")
        #expect(viewModel.state.sheet?.refusals == 2)
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)
        #expect(viewModel.state.sheet?.certificate == .chosen(name: TestCertificate.aName))
        #expect(harness.certificates.saveCount == 0)
    }

    @Test func `a file that is not a certificate is said, and another file can be picked`() throws {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        try viewModel.certificateFilePicked(file(Data("hello".utf8), named: "notes.p12"))

        viewModel.submitCertificatePassphrase("anything")
        #expect(viewModel.state.sheet?.certificate == .askingPassphrase(file: "notes.p12", error: .notACertificate))

        try viewModel.certificateFilePicked(file())
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)
        #expect(viewModel.state.sheet?.certificate == .chosen(name: TestCertificate.aName))
    }

    @Test func `a file that cannot be read is said`() {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()

        viewModel.certificateFilePicked(folder.appending(path: "missing.p12"))

        #expect(viewModel.state.sheet?.certificate == .askingPassphrase(file: "missing.p12", error: .notACertificate))
    }

    @Test func `cancelling gives the sheet back as it was`() throws {
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        try viewModel.certificateFilePicked(file())

        viewModel.cancelCertificate()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }

    @Test func `the sheet being closed forgets the file and the certificate`() throws {
        let viewModel = viewModel()
        try chooseCertificate(viewModel)

        viewModel.dismissInstanceSheet()
        viewModel.openInstanceSheet()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
        #expect(harness.certificates.saveCount == 0)
    }

    // MARK: Saving (User Story 1)

    @Test func `saving checks the instance with the certificate, then saves it with the address`() async throws {
        let other = FakeMonica()
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        try viewModel.certificateFilePicked(file())
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.instanceURL == other.base)
        #expect(harness.certificates.name(for: other.base) == TestCertificate.aName)
        #expect(harness.certificates.saveCount == 1)
    }

    @Test func `a failed check saves nothing: neither the address nor the certificate`() async throws {
        let other = FakeMonica()
        other.settings.override = { _ in .failure(.clientCertificateRejected) }
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        try viewModel.certificateFilePicked(file())
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .certificateRejected)
        #expect(viewModel.state.sheet?.certificate == .chosen(name: TestCertificate.aName))
        #expect(harness.repository.url == harness.monica.base)
        #expect(harness.certificates.saveCount == 0)
        #expect(harness.certificates.eraseCount == 0)
    }

    @Test func `a certificate that cannot be saved keeps the previous instance`() async throws {
        let certificates = FakeClientCertificates(failsSaves: true)
        let viewModel = WelcomeViewModel(
            instanceRepository: harness.repository, checker: harness.checker, sessionManager: harness.sessionManager,
            certificates: certificates
        )
        let other = FakeMonica()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        try viewModel.certificateFilePicked(file())
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .certificateUnavailable)
        #expect(harness.repository.url == harness.monica.base)
    }

    @Test func `the instance requiring a certificate is told, with the sheet kept open`() async {
        let other = FakeMonica()
        other.settings
            .override = { _ in .data(400, Data("<html>No required SSL certificate was sent</html>".utf8), contentType: "text/html") }
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .certificateRequired)
        #expect(harness.repository.url == harness.monica.base)
    }

    // MARK: Change or remove (User Story 3)

    @Test func `the saved certificate is shown when the sheet opens on its instance`() throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let viewModel = viewModel()

        viewModel.openInstanceSheet()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: TestCertificate.aName))
    }

    @Test func `choosing another certificate keeps the session, and replaces the old one once checked`() async throws {
        try await harness.signIn()
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let generation = harness.sessionManager.generation
        let viewModel = viewModel()
        try chooseCertificate(viewModel, data: TestCertificate.b)

        await viewModel.saveInstance()

        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.bName)
        #expect(harness.sessionManager.session != nil)
        #expect(harness.sessionManager.generation == generation)
    }

    @Test func `a new certificate that fails the check leaves the old one and the session`() async throws {
        try await harness.signIn()
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        harness.monica.settings.override = { _ in .failure(.clientCertificateRejected) }
        let viewModel = viewModel()
        try chooseCertificate(viewModel, data: TestCertificate.b)

        await viewModel.saveInstance()

        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `removing marks the certificate, and saving erases it after a check without it`() async throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        let viewModel = viewModel()
        viewModel.openInstanceSheet()

        viewModel.removeCertificate()
        #expect(viewModel.state.sheet?.certificate == .removed)
        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)

        await viewModel.saveInstance()
        #expect(harness.certificates.name(for: harness.monica.base) == nil)
        #expect(harness.certificates.eraseCount == 1)
    }

    @Test func `a removed certificate is not presented by the check`() async throws {
        try harness.certificates.save(saved(harness.monica), for: harness.monica.base)
        harness.monica.settings.override = { _ in .data(400, Data("<html>x</html>".utf8), contentType: "text/html") }
        let viewModel = viewModel()
        viewModel.openInstanceSheet()
        viewModel.removeCertificate()

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .certificateRequired)
        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)
    }

    @Test func `removing a chosen certificate gives back what was saved`() throws {
        let viewModel = viewModel()
        try chooseCertificate(viewModel)

        viewModel.removeCertificate()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }
}
