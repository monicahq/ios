// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

extension Harness {
    /// Signed in to the three vaults of the fake, the vaults list loaded (so the copy holds them).
    func signedInToKnowledge(id: String = "personal") async throws -> KnowledgeViewModel {
        monica.settings.vaults = FakeMonica.threeVaults
        try await signIn()
        _ = try await vaultRepository.vaults()
        return knowledge(id: id)
    }

    func knowledge(id: String) -> KnowledgeViewModel {
        KnowledgeViewModel(id: id, vaults: vaultRepository, knowledge: knowledgeRepository, locale: Locale(identifier: "en_US"))
    }
}

extension KnowledgeViewModel {
    /// The contents shown, when shown.
    var contents: KnowledgeContents? {
        if case let .loaded(contents, _) = state.contents {
            contents
        } else {
            nil
        }
    }
}

/// The Knowledge screen's view model online (spec, user story 1).
@MainActor
struct KnowledgeViewModelTests {
    private let harness = Harness()

    @Test func `it loads, then shows every folder in order with its notes and lists`() async throws {
        let viewModel = try await harness.signedInToKnowledge()
        #expect(viewModel.state.contents == .loading)

        await viewModel.load()

        let contents = try #require(viewModel.contents)
        #expect(viewModel.state.contents.staleSince == nil)
        #expect(contents.folders.map(\.name) == ["Home", "Travel", "Health"])
        #expect(contents.folders[1].documents.map(\.title) == ["Lisbon", "Restaurants", "Trip journal"])
        #expect(viewModel.state.vault.vault?.name == "Personal")
        #expect(viewModel.state.vaults.count == 3)
    }

    @Test func `an empty folder is shown with nothing in it`() async throws {
        let viewModel = try await harness.signedInToKnowledge()

        await viewModel.load()

        #expect(viewModel.contents?.folders.last?.documents == [])
        #expect(viewModel.contents?.folders.last?.count == nil)
    }

    @Test func `a vault with no folder shows Knowledge empty`() async throws {
        harness.monica.settings.knowledge = .empty
        let viewModel = try await harness.signedInToKnowledge()

        await viewModel.load()

        #expect(viewModel.contents?.isEmpty == true)
    }

    @Test func `a failure with nothing kept says why, and trying again loads`() async throws {
        let viewModel = try await harness.signedInToKnowledge()
        harness.monica.settings.override = { request in
            request.url.path().contains("/knowledge/") ? .json(503, #"{"message":"Down"}"#) : nil
        }

        await viewModel.load()
        #expect(viewModel.state.contents == .failed(.unavailable))

        harness.monica.settings.override = nil
        await viewModel.tryAgain()
        #expect(viewModel.contents?.folders.count == 3)
    }

    @Test func `a deleted vault is not found and its Knowledge forgotten`() async throws {
        let viewModel = try await harness.signedInToKnowledge()
        await viewModel.load()
        harness.monica.settings.goneVaultIDs = ["personal"]

        await viewModel.refresh()

        #expect(viewModel.state.contents == .notFound)
        #expect(viewModel.state.vault == .notFound)
        #expect(harness.knowledgeRepository.cachedContents(vaultID: "personal") == nil)
    }

    @Test func `refresh shows what changed on the web`() async throws {
        let viewModel = try await harness.signedInToKnowledge()
        await viewModel.load()
        harness.monica.settings.knowledge.folders.removeLast()

        await viewModel.refresh()

        #expect(viewModel.contents?.folders.map(\.name) == ["Home", "Travel"])
    }

    @Test func `a session ending changes nothing: the root view leaves`() async throws {
        let viewModel = try await harness.signedInToKnowledge()
        await harness.sessionManager.logOut()

        await viewModel.load()

        #expect(viewModel.state.contents == .loading)
    }
}
