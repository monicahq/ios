// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// `ContactFileRepository`: a contact's file fetched when opened, kept in the copy's folder only
/// while it is shown.
@MainActor
struct ContactFileRepositoryTests {
    private let harness = Harness()

    private func signedIn() async throws {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        try await harness.signIn()
    }

    private func file(_ id: String, name: String = "apartment-20-lease.pdf") throws -> TemplateFile {
        let address = try url("\(harness.monica.base)/api/v1/vaults/personal/contacts/chandlerbing/files/\(id)/content")
        return TemplateFile(id: id, name: name, mimeType: "application/pdf", size: 16, content: address)
    }

    @Test func `writes the file under its name in the copy's downloads`() async throws {
        try await signedIn()

        let written = try await harness.contactFileRepository.download(file("lease"))

        #expect(written.lastPathComponent == "apartment-20-lease.pdf")
        #expect(try Data(contentsOf: written) == FakeMonica.tinyPDF)
        let downloads = try #require(harness.offlineCopy.downloads)
        #expect(written.path().hasPrefix(downloads.path()))
    }

    @Test func `a file the instance does not give is not found`() async throws {
        try await signedIn()

        await #expect(throws: ApiError.notFound) { _ = try await harness.contactFileRepository.download(file("gone")) }
    }

    @Test func `offline, the download fails as unreachable`() async throws {
        try await signedIn()
        harness.monica.settings.unreachable = true

        await #expect(throws: ApiError.failed(.unreachable)) { _ = try await harness.contactFileRepository.download(file("lease")) }
    }

    @Test func `a file without an address, or with no copy open, cannot be fetched`() async throws {
        try await signedIn()
        let noAddress = TemplateFile(id: "x", name: "x.pdf", mimeType: nil, size: nil, content: nil)

        await #expect(throws: ApiError.failed(.unexpectedAnswer)) { _ = try await harness.contactFileRepository.download(noAddress) }
        harness.offlineCopy.erase()
        await #expect(throws: ApiError.failed(.unexpectedAnswer)) { _ = try await harness.contactFileRepository.download(file("lease")) }
    }

    @Test func `a name that would leave the folder is kept inside`() async throws {
        try await signedIn()

        let written = try await harness.contactFileRepository.download(file("lease", name: "../../secret"))

        #expect(written.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent == "Downloads")
        #expect(ContactFileRepository.safeName(".hidden") == "file.hidden")
    }

    @Test func `remove deletes the file and its folder, and nothing outside downloads`() async throws {
        try await signedIn()
        let written = try await harness.contactFileRepository.download(file("lease"))

        harness.contactFileRepository.remove(written)

        #expect(FileManager.default.fileExists(atPath: written.deletingLastPathComponent().path()) == false)
        let outside = FileManager.default.temporaryDirectory.appending(path: "keep-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        harness.contactFileRepository.remove(outside.appending(path: "a.pdf"))
        #expect(FileManager.default.fileExists(atPath: outside.path()))
    }
}
