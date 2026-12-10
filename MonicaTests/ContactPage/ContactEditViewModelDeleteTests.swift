// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// Deleting the contact from the sheet. See `specs/014-contact-edit/spec.md`, User Story 2.
@MainActor
struct ContactEditViewModelDeleteTests {
    private let harness = Harness()

    private func deleteRequests() -> [FakeMonica.Request] {
        harness.monica.requests.filter { $0.method == "DELETE" }
    }

    @Test func `deleting asks first, and sends nothing before`() async throws {
        let viewModel = try await harness.editing()

        viewModel.askDelete()

        #expect(viewModel.state.isConfirmingDelete)
        #expect(deleteRequests().isEmpty)
    }

    @Test func `cancelling the confirmation sends nothing`() async throws {
        let viewModel = try await harness.editing()
        viewModel.askDelete()

        viewModel.cancelDelete()

        #expect(!viewModel.state.isConfirmingDelete)
        #expect(deleteRequests().isEmpty)
        #expect(!viewModel.state.deleted)
    }

    @Test func `confirming deletes the contact once`() async throws {
        let viewModel = try await harness.editing()
        viewModel.askDelete()

        async let first: Void = viewModel.confirmDelete()
        async let second: Void = viewModel.confirmDelete()
        _ = await (first, second)

        #expect(viewModel.state.deleted)
        #expect(!viewModel.state.isConfirmingDelete)
        #expect(deleteRequests().count == 1)
        #expect(harness.contactPageRepository.cachedPart(.contact, vaultID: "personal", contactID: "chandlerbing") == nil)
    }

    @Test func `the contact that represents the person cannot be deleted`() async throws {
        let viewModel = try await harness.editing("rossgeller", isMe: true)

        #expect(!viewModel.state.canDelete)
        viewModel.askDelete()
        #expect(!viewModel.state.isConfirmingDelete)
        await viewModel.confirmDelete()
        #expect(deleteRequests().isEmpty)
    }

    @Test func `a refusal says it in the instance's words`() async throws {
        let viewModel = try await harness.editing("rossgeller")
        // The page said otherwise, but the instance decides.
        harness.monica.settings.contactSheets["rossgeller"]?.contact = FakeMonica.contactJSON(
            id: "rossgeller",
            name: "Ross Geller",
            isMe: true
        )

        await viewModel.confirmDelete()

        guard case let .refused(message) = viewModel.state.failure(of: .delete) else {
            Issue.record("Expected a refusal, got \(String(describing: viewModel.state.failed))")
            return
        }
        #expect(!message.isEmpty)
        #expect(!viewModel.state.deleted)
    }

    @Test func `offline says so, and Try again deletes`() async throws {
        let viewModel = try await harness.editing()
        harness.monica.settings.failingContactRoutes = [.delete]

        await viewModel.confirmDelete()

        #expect(viewModel.state.failure(of: .delete) == .offline)
        #expect(!viewModel.state.deleted)

        harness.monica.settings.failingContactRoutes = []
        _ = await viewModel.tryAgain()

        #expect(viewModel.state.deleted)
        #expect(viewModel.state.failed == nil)
    }

    @Test func `the sheet stays while the deletion is under way`() async throws {
        let viewModel = try await harness.editing()

        async let deleting: Void = viewModel.confirmDelete()
        // The deletion has started but not been answered yet.
        await Task.yield()
        #expect(viewModel.state.running == .delete)
        let closed = viewModel.cancel()
        await deleting

        #expect(!closed)
        #expect(!viewModel.state.isConfirmingDiscard)
        #expect(viewModel.state.deleted)
    }
}
