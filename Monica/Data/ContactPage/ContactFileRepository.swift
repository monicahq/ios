// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The files a contact's fields hold, fetched from the instance when the person opens one and
/// written to the offline copy's `downloads` folder only while it is previewed: protected, never
/// backed up, and erased with the copy at every session end. See
/// `specs/010-contact-page-fields/research.md`, R7.
@MainActor
final class ContactFileRepository {
    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
    }

    /// Fetches `file` and returns where it was written, under its own name so the preview shows it.
    func download(_ file: TemplateFile) async throws(ApiError) -> URL {
        guard let address = file.content else { throw .failed(.unexpectedAnswer) }
        let response: MonicaClient.Response
        do {
            response = try await sessionManager.authorizedFile(at: address)
        } catch {
            throw ApiError(error)
        }
        switch response.status {
        case 200: break
        case 404: throw .notFound
        default: throw .failed(.unexpectedAnswer)
        }
        // Asked after the answer: the session, and so the copy, may have changed meanwhile.
        guard let downloads = offlineCopy.downloads else { throw .failed(.unexpectedAnswer) }
        let folder = downloads.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let url = folder.appending(path: Self.safeName(file.name))
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try response.data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            throw .failed(.unexpectedAnswer)
        }
        return url
    }

    /// Removes a file `download` wrote, and its folder.
    func remove(_ url: URL) {
        let folder = url.deletingLastPathComponent()
        // Only a folder `download` made: one inside `Downloads`.
        guard folder.deletingLastPathComponent().lastPathComponent == "Downloads" else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    /// The name without what could leave the folder ("/", "..").
    static func safeName(_ name: String) -> String {
        let cleaned = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return cleaned.isEmpty || cleaned.hasPrefix(".") ? "file" + cleaned : cleaned
    }
}
