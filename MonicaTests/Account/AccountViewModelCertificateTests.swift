// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// The instance sheet of the settings menu, where the person is signed in: a certificate goes
/// with the address, and only once the person confirmed leaving the current instance.
@MainActor
struct AccountViewModelCertificateTests {
    private let harness = Harness()
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)

    private func viewModel() async throws -> AccountViewModel {
        try await harness.signIn()
        return AccountViewModel(
            sessionManager: harness.sessionManager, instanceRepository: harness.repository, checker: harness.checker,
            profiles: harness.profileRepository, certificates: harness.certificates
        )
    }

    private func pick(_ viewModel: AccountViewModel, _ data: Data = TestCertificate.a) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "client.p12")
        try data.write(to: url)
        viewModel.certificateFilePicked(url)
        viewModel.submitCertificatePassphrase(TestCertificate.passphrase)
    }

    @Test func `the sheet shows the certificate saved for the current instance`() async throws {
        try harness.certificates.save(
            harness.certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: harness.monica.base
        )
        let viewModel = try await viewModel()

        viewModel.openInstanceSheet()

        #expect(viewModel.state.sheet?.certificate == .unchanged(name: TestCertificate.aName))
    }

    @Test func `a certificate chosen for another instance is saved once the switch is confirmed`() async throws {
        let other = FakeMonica()
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        try pick(viewModel)

        await viewModel.saveInstance()
        #expect(viewModel.state.confirmSwitchTo == other.base)
        #expect(harness.certificates.saveCount == 0)

        await viewModel.switchInstance(to: other.base)
        #expect(harness.certificates.name(for: other.base) == TestCertificate.aName)
        #expect(harness.sessionManager.session == nil)
    }

    @Test func `cancelling the switch saves nothing`() async throws {
        let other = FakeMonica()
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        try pick(viewModel)
        await viewModel.saveInstance()

        viewModel.cancelSwitch()

        #expect(harness.certificates.saveCount == 0)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `switching without a certificate erases the one of the instance left`() async throws {
        try harness.certificates.save(
            harness.certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: harness.monica.base
        )
        let other = FakeMonica()
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        viewModel.changeDraft(other.host)
        await viewModel.saveInstance()

        await viewModel.switchInstance(to: other.base)

        #expect(harness.certificates.name(for: harness.monica.base) == nil)
        #expect(harness.certificates.eraseCount == 1)
    }

    @Test func `changing only the certificate keeps the session and asks nothing`() async throws {
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        try pick(viewModel)

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet == nil)
        #expect(viewModel.state.confirmSwitchTo == nil)
        #expect(harness.certificates.name(for: harness.monica.base) == TestCertificate.aName)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `a certificate that fails the check is not saved and keeps the sheet open`() async throws {
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        try pick(viewModel)
        harness.monica.settings.override = { _ in .failure(.clientCertificateRejected) }

        await viewModel.saveInstance()

        #expect(viewModel.state.sheet?.error == .certificateRejected)
        #expect(harness.certificates.saveCount == 0)
    }

    @Test func `removing the certificate of the current instance erases it once checked`() async throws {
        try harness.certificates.save(
            harness.certificates.open(TestCertificate.a, passphrase: TestCertificate.passphrase), for: harness.monica.base
        )
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()

        viewModel.removeCertificate()
        await viewModel.saveInstance()

        #expect(harness.certificates.name(for: harness.monica.base) == nil)
        #expect(harness.sessionManager.session != nil)
    }

    @Test func `cancelling and dismissing give the sheet back as it was`() async throws {
        let viewModel = try await viewModel()
        viewModel.openInstanceSheet()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "client.p12")
        try TestCertificate.a.write(to: url)

        viewModel.certificateFilePicked(url)
        viewModel.cancelCertificate()
        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))

        try pick(viewModel)
        viewModel.dismissInstanceSheet()
        viewModel.openInstanceSheet()
        #expect(viewModel.state.sheet?.certificate == .unchanged(name: nil))
    }
}
