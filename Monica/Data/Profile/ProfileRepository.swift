// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
import SwiftData

/// The single source of truth for the signed-in person's profile: read from `/api/v1/me`, kept in the
/// offline copy, and changed only through the instance. Their photo is kept with the other photos
/// (`AvatarRepository`). Passwords pass through and are never kept. See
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
    private let avatars: AvatarRepository
    private let now: () -> Date

    init(sessionManager: SessionManager, offlineCopy: OfflineCopy, avatars: AvatarRepository, now: @escaping () -> Date = Date.init) {
        self.sessionManager = sessionManager
        self.offlineCopy = offlineCopy
        self.avatars = avatars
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

    /// The person's photo at `size`, asked again after an hour; nil without a photo, or when the
    /// instance cannot be reached and none was kept.
    func photo(_ size: PhotoSize) async -> Data? {
        guard let address = photoAddress(size) else { return nil }
        return await avatars.avatar(at: address)
    }

    /// The person's photo at `size` as the phone holds it, without asking the instance.
    func cachedPhoto(_ size: PhotoSize) -> Data? {
        photoAddress(size).flatMap { avatars.cached(at: $0) }
    }

    /// Where the photo at `size` is read; nil without a photo or without a session.
    private func photoAddress(_ size: PhotoSize) -> URL? {
        guard cached()?.value.hasPhoto == true, let base = sessionManager.session?.instance else { return nil }
        return URL(string: "\(base)/api/v1/me/photo/\(size.rawValue)")
    }

    /// The languages the instance offers, named in the app's language. 404 on an instance older than
    /// the preferences API.
    func languages() async throws(ApiError) -> [Language] {
        let list: ApiList<Language> = try await get("/api/v1/languages").decoded()
        return list.items
    }

    /// The time zones the instance's search offers, named in the app's language. 404 on an instance
    /// older than the preferences API.
    func timezones() async throws(ApiError) -> [TimeZoneEntry] {
        let list: ApiList<TimeZoneEntry> = try await get("/api/v1/timezones").decoded()
        return list.items
    }

    /// Keeps the descriptions of the current language and zone with the preferences, so they read
    /// offline. Returns the preferences kept.
    @discardableResult
    func remember(language: Language?, zone: TimeZoneEntry?) -> AccountPreferences? {
        guard var profile = cached()?.value, profile.preferences != nil else { return nil }
        profile.preferences?.language = language
        profile.preferences?.zone = zone
        store(profile, syncedAt: row()?.syncedAt)
        return profile.preferences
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
        avatars.forget(PhotoSize.allCases.compactMap(photoAddress))
        return profile
    }

    /// Removes the photo, so the initials show again.
    func removePhoto() async throws(ApiError) -> Profile {
        let addresses = PhotoSize.allCases.compactMap(photoAddress)
        let profile = try await keep(send("DELETE", "/photo", json: nil))
        avatars.forget(addresses)
        return profile
    }

    /// Changes the address the person signs in with; the instance checks the password first.
    func changeEmail(_ email: String, password: String) async throws(ApiError) -> Profile {
        try await keep(send("PUT", "/email", json: Self.json(["email": email, "password": password])))
    }

    /// Changes one of the language, the formats or the links.
    func savePreferences(_ change: PreferencesChange) async throws(ApiError) -> Profile {
        try await keep(send("PUT", "/preferences", json: change.body))
    }

    /// Changes the time zone dates and times are written in for the person.
    func saveTimezone(_ timezone: String) async throws(ApiError) -> Profile {
        try await keep(send("PUT", "/timezone", json: Self.json(["timezone": timezone])))
    }

    /// Shows the list of vaults on the web, or skips it for the default vault.
    func saveVaultList(shown: Bool) async throws(ApiError) -> Profile {
        let body = (try? JSONSerialization.data(withJSONObject: ["shows_vault_list": shown])) ?? Data("{}".utf8)
        return try await keep(send("PUT", "/vault-list", json: body))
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

    private func get(_ path: String) async throws(ApiError) -> MonicaClient.Response {
        do {
            return try await sessionManager.authorized("GET", path, json: nil, contentType: "application/json")
        } catch {
            throw .failed(error)
        }
    }

    /// Reads the profile an answer holds, keeps it, and tells the session the name and address.
    private func keep(_ response: MonicaClient.Response) throws(ApiError) -> Profile {
        let document: ProfileDocument = try response.decoded()
        var profile = document.profile
        let previous = cached()?.value
        // The descriptions stay while the language and the zone they describe do.
        if let kept = previous?.preferences, profile.preferences?.locale == kept.locale {
            profile.preferences?.language = kept.language
        }
        if let kept = previous?.preferences, profile.preferences?.timezone == kept.timezone {
            profile.preferences?.zone = kept.zone
        }
        if previous?.hasPhoto != profile.hasPhoto || previous?.updatedAt != profile.updatedAt {
            // A new, removed or replaced photo: fetched again rather than waiting for the hour the
            // instance allows, since the app keeps no URL cache.
            photos = [:]
        }
        store(profile)
        sessionManager.updatePerson(name: profile.name, email: profile.email)
        return profile
    }

    /// Writes `profile` into the copy, as read from the instance at `syncedAt` (now by default).
    private func store(_ profile: Profile, syncedAt: Date? = nil) {
        guard let context = offlineCopy.context, let data = try? JSONEncoder().encode(profile) else { return }
        let syncedAt = syncedAt ?? now()
        if let row = row() {
            row.content = data
            row.serverUpdatedAt = profile.updatedAt
            row.syncedAt = syncedAt
        } else {
            context.insert(CachedProfile(content: data, serverUpdatedAt: profile.updatedAt, syncedAt: syncedAt))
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
