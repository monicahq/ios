// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// A contact's page opening its images full screen and its files in the preview
/// (`specs/010-contact-page-fields`, Story 6).
@MainActor
struct ContactViewModelFilesTests {
    private let harness = Harness()

    private func signedIn() async throws -> ContactViewModel {
        harness.monica.settings.vaults = FakeMonica.threeVaults
        harness.monica.settings.contactSheets = FakeMonica.sheetsOfTheDesign
        try await harness.signIn()
        return ContactViewModel(
            vaultID: "personal",
            contactID: "chandlerbing",
            repository: harness.contactPageRepository,
            avatars: harness.avatarRepository,
            files: harness.contactFileRepository,
            search: harness.searchRepository
        )
    }

    private func onGeneral() async throws -> ContactViewModel {
        let viewModel = try await signedIn()
        await viewModel.load()
        viewModel.select(.page("p-general"))
        return viewModel
    }

    private func lease(_ viewModel: ContactViewModel) throws -> TemplateFile {
        let field = viewModel.state.selectedPage?.sections.flatMap(\.fields).first { $0.id == "f-lease" }
        return try #require(field?.file)
    }

    @Test func `the images of the page shown are loaded with the photos`() async throws {
        let viewModel = try await onGeneral()
        #expect(viewModel.state.imageAddresses.count == 3)

        await viewModel.loadAvatars()

        #expect(viewModel.state.imageAddresses.isEmpty)
        let first = try #require(viewModel.state.selectedPage?.images.first)
        #expect(viewModel.state.avatars[first.address] == FakeMonica.tinyPNG)
    }

    @Test func `no image is asked for Overview`() async throws {
        let viewModel = try await signedIn()
        await viewModel.load()

        #expect(viewModel.state.imageAddresses.isEmpty)
    }

    @Test func `an image opens full screen on itself, pages, and closes`() async throws {
        let viewModel = try await onGeneral()
        let images = try #require(viewModel.state.selectedPage?.images)

        viewModel.openImage(at: images[1].address)

        #expect(viewModel.state.gallery == Gallery(images: images, index: 1))
        #expect(viewModel.state.gallery?.current?.caption == "Hudson Highlands, 2010")
        viewModel.showImage(2)
        #expect(viewModel.state.gallery?.index == 2)
        viewModel.showImage(7)
        #expect(viewModel.state.gallery?.index == 2)
        viewModel.closeGallery()
        #expect(viewModel.state.gallery == nil)
    }

    @Test func `an address not of the page opens nothing`() async throws {
        let viewModel = try await onGeneral()

        try viewModel.openImage(at: url("https://elsewhere.test/a.png"))

        #expect(viewModel.state.gallery == nil)
    }

    @Test func `a file opens in the preview, and closing it removes it from the phone`() async throws {
        let viewModel = try await onGeneral()

        try await viewModel.openFile(lease(viewModel))

        let url = try #require(viewModel.state.preview?.readyURL)
        #expect(FileManager.default.fileExists(atPath: url.path()))
        viewModel.closePreview()
        #expect(viewModel.state.preview == nil)
        #expect(FileManager.default.fileExists(atPath: url.path()) == false)
    }

    @Test func `a file the instance does not give says it is not available`() async throws {
        let viewModel = try await onGeneral()
        let gone = try TemplateFile(
            id: "gone", name: "gone.pdf", mimeType: nil, size: nil,
            content: url("\(harness.monica.base)/api/v1/vaults/personal/contacts/chandlerbing/files/gone/content")
        )

        await viewModel.openFile(gone)

        #expect(viewModel.state.preview == .failed(gone, .unavailable))
        viewModel.closePreview()
        #expect(viewModel.state.preview == nil)
    }

    @Test func `offline, a file says it is not available offline`() async throws {
        let viewModel = try await onGeneral()
        let file = try lease(viewModel)
        harness.monica.settings.unreachable = true

        await viewModel.openFile(file)

        #expect(viewModel.state.preview == .failed(file, .offline))
    }

    @Test func `a session ending while a file comes leaves no preview`() async throws {
        let viewModel = try await onGeneral()
        let file = try lease(viewModel)
        await harness.sessionManager.logOut()

        await viewModel.openFile(file)

        #expect(viewModel.state.preview == nil)
    }
}
