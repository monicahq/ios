// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for the signed-in person's profile: read from `/api/v1/me`, kept in the
/// offline copy, and changed only through the instance. Their photo stays in memory, for the session
/// that fetched it. Passwords pass through and are never kept. See
/// `specs/017-settings-menu-profile/contracts/monica-api.md` and `research.md`, R4, R5 and R7.
@MainActor
final class ProfileRepository {
    /// The two sizes the instance keeps a photo at: the account button, and the profile page.
    enum PhotoSize: Int, CaseIterable {
        case small = 96
        case large = 192
    }

    private let sessionManager: SessionManager
    private let offlineCopy: OfflineCopy
    private let now: () -> Date
    private var photos: [PhotoSize: Data] = [:]
    /// The session the photos kept belong to.
    private var photoOwner: UUID?

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.now = now
    }

    // MARK: Reading

    /// The profile as the instance last answered it, or nil when none was kept or it cannot be read.
    func cached() -> Cached<Profile>? {
        guard let row = row(), let profile = try? JSONDecoder().decode(Profile.self, from: row.content) else { return nil }
        return Cached(value: profile, updatedAt: row.syncedAt)
    }

    /// The profile as the instance answers it now, kept in the copy.
    func profile() async throws(ApiError) -> Profile {
        try await keep(send("GET", "", json: nil))
    }

    /// The person's photo at `size`, fetched once per session and change; nil without a photo, or when
    /// the instance cannot be reached.
    func photo(_ size: PhotoSize) async -> Data? {
        forgetAnotherSession()
        guard cached()?.value.hasPhoto == true else { return nil }
        if let photo = photos[size] {
            return photo
        }
        guard let base = sessionManager.session?.instance,
              let address = URL(string: "\(base)/api/v1/me/photo/\(size.rawValue)"),
              let response = try? await sessionManager.authorizedImage(at: address),
              response.status == 200,
              response.contentType?.lowercased().hasPrefix("image/") == true
        else { return nil }
        // The session may have changed while the photo came: it is not kept for the next one.
        forgetAnotherSession()
        guard photoOwner != nil else { return nil }
        photos[size] = response.data
        return response.data
    }

    // MARK: Changing

    /// Changes the first and last names, sent as typed.
    func saveName(firstName: String, lastName: String) async throws(ApiError) -> Profile {
        try await keep(send("PUT", "", json: Self.json(["first_name": firstName, "last_name": lastName])))
    }

    /// Puts up a photo in place of the initials or of the photo there was: a JPEG already prepared.
    func uploadPhoto(_ jpeg: Data) async throws(ApiError) -> Profile {
        let body = MultipartBody(parts: [MultipartPart(
            name: "photo",
            content: .file(name: "photo.jpg", contentType: "image/jpeg", data: jpeg)
        )])
        let profile = try await keep(send("POST", "/photo", json: body.data, contentType: body.contentType))
        // The address stays the same when the photo is replaced: the new one is fetched next time.
        photos = [:]
        return profile
    }

    /// Removes the photo, so the initials show again.
    func removePhoto() async throws(ApiError) -> Profile {
        try await keep(send("DELETE", "/photo", json: nil))
    }

    /// Changes the address the person signs in with; the instance checks the password first.
    func changeEmail(_ email: String, password: String) async throws(ApiError) -> Profile {
        try await keep(send("PUT", "/email", json: Self.json(["email": email, "password": password])))
    }

    /// Deletes the account and everything in it, then ends the session on the phone: the instance has
    /// already ended every token, and the offline copy is erased.
    func deleteAccount(password: String) async throws(ApiError) {
        try await send("DELETE", "", json: Self.json(["password": password])).succeeded()
        photos = [:]
        sessionManager.accountDeleted()
    }

    // MARK: Private

    private func send(
        _ method: String, _ route: String, json: Data?, contentType: String = "application/json"
    ) async throws(ApiError) -> MonicaClient.Response {
        do {
            return try await sessionManager.authorized(method, "/api/v1/me\(route)", json: json, contentType: contentType)
        } catch {
            throw .failed(error)
        }
    }

    /// Reads the profile an answer holds, keeps it, and tells the session the name and address.
    private func keep(_ response: MonicaClient.Response) throws(ApiError) -> Profile {
        let document: ProfileDocument = try response.decoded()
        let profile = document.profile
        let previous = cached()?.value
        if previous?.hasPhoto != profile.hasPhoto || previous?.updatedAt != profile.updatedAt {
            // A new, removed or replaced photo: fetched again rather than waiting for the hour the
            // instance allows, since the app keeps no URL cache.
            photos = [:]
        }
        store(profile)
        sessionManager.updatePerson(name: profile.name, email: profile.email)
        return profile
    }

    private func store(_ profile: Profile) {
        guard let context = offlineCopy.context, let data = try? JSONEncoder().encode(profile) else { return }
        if let row = row() {
            row.content = data
            row.serverUpdatedAt = profile.updatedAt
            row.syncedAt = now()
        } else {
            context.insert(CachedProfile(content: data, serverUpdatedAt: profile.updatedAt, syncedAt: now()))
        }
        offlineCopy.save()
    }

    private func row() -> CachedProfile? {
        var descriptor = FetchDescriptor<CachedProfile>()
        descriptor.fetchLimit = 1
        return try? offlineCopy.context?.fetch(descriptor).first
    }

    /// Empties the photos when they belong to another session than the current one, or to none.
    private func forgetAnotherSession() {
        let current = sessionManager.session?.copyOwner
        guard current != photoOwner else { return }
        photos = [:]
        photoOwner = current
    }

    private static func json(_ body: [String: String]) -> Data {
        (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data("{}".utf8)
    }
}
