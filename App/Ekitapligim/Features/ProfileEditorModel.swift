import Foundation
import Combine
import EkitapligimCore

struct ProfileEditorFields: Equatable, Sendable {
    var about: String
    var location: String
    var website: String
    var activityVisible: Bool
}

@MainActor
final class ProfileEditorModel: ObservableObject {
    typealias Save = @Sendable (ProfileEditorFields) async throws -> ProfileDTO
    typealias Remove = @Sendable (ProfileImageKind) async throws -> Void
    typealias Upload = @Sendable (ProfileImageKind, Data) async throws -> Void
    static let maxImageBytes = 12 * 1024 * 1024

    @Published var about = ""
    @Published var location = ""
    @Published var website = ""
    @Published var activityVisible = true
    @Published private(set) var isSaving = false
    @Published private(set) var uploadingKind: ProfileImageKind?
    @Published private(set) var errorMessage: String?
    @Published private(set) var uploadError: String?
    @Published private(set) var profile: ProfileDTO?
    private var loadedFields = false
    private var sessionID: UUID?
    private var generation = UUID()
    private var saveProfile: Save?
    private var uploadPhoto: Upload?
    private var removePhoto: Remove?
    @Published private(set) var removingKind: ProfileImageKind?
    private var sessionIsCurrent: @MainActor () -> Bool = { false }
    var isBusy: Bool { isSaving || uploadingKind != nil || removingKind != nil }
    var canSave: Bool { loadedFields && sessionIsCurrent() && profile?.canEdit != false && !isBusy }
    var canUploadAvatar: Bool { loadedFields && sessionIsCurrent() && profile?.canUploadAvatar != false && !isBusy }
    var canUploadBanner: Bool { loadedFields && sessionIsCurrent() && profile?.canUploadBanner != false && !isBusy }

    func configure(repository: ProfileRepository, profile: ProfileDTO?, sessionID: UUID,
                   isCurrentSession: @escaping @MainActor () -> Bool) {
        configure(profile: profile, sessionID: sessionID, save: {
            try await repository.updateProfile(about: $0.about, location: $0.location,
                                               website: $0.website, activityVisible: $0.activityVisible)
        }, upload: { kind, data in
            _ = try await repository.uploadImage(kind: kind,
                fileName: kind == .avatar ? "avatar.jpg" : "banner.jpg", mimeType: "image/jpeg", data: data)
        }, remove: { try await repository.removeImage(kind: $0) }, isCurrentSession: isCurrentSession)
    }

    func configure(profile: ProfileDTO?, sessionID: UUID, save: @escaping Save, upload: @escaping Upload, remove: Remove? = nil,
                   isCurrentSession: @escaping @MainActor () -> Bool = { true }) {
        if self.sessionID != sessionID || (self.profile != nil && self.profile?.id != profile?.id) {
            generation = UUID()
            loadedFields = false
            about = ""; location = ""; website = ""; activityVisible = true
            isSaving = false; removingKind = nil; uploadingKind = nil; errorMessage = nil; uploadError = nil
        }
        self.sessionID = sessionID
        self.profile = profile
        saveProfile = save
        uploadPhoto = upload
        removePhoto = remove
        sessionIsCurrent = isCurrentSession
        // A media upload refreshes the server profile. Never overwrite the unsaved draft.
        if !loadedFields, let profile {
            about = profile.about ?? ""
            location = profile.location ?? ""
            website = profile.website ?? ""
            activityVisible = profile.activityVisible ?? true
            loadedFields = true
        }
    }

    /// The server only accepts http(s) URLs. "www.example.com" would be rejected outright,
    /// so a bare host gets an https scheme; anything else is sent unchanged for validation.
    static func normalizedWebsite(_ raw: String) -> String {
        let value = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        guard !value.isEmpty, !value.contains("://"), !value.contains(" "), value.contains(".") else { return value }
        return String(("https://" + value).prefix(200))
    }

    func save() async -> ProfileDTO? {
        guard canSave, let saveProfile else { return nil }
        let requestID = generation
        let fields = ProfileEditorFields(
            about: String(about.prefix(5_000)).trimmingCharacters(in: .whitespacesAndNewlines),
            location: String(location.prefix(100)).trimmingCharacters(in: .whitespacesAndNewlines),
            website: Self.normalizedWebsite(website),
            activityVisible: activityVisible)
        isSaving = true
        errorMessage = nil
        defer { if generation == requestID { isSaving = false } }
        do {
            let result = try await saveProfile(fields)
            guard generation == requestID, sessionIsCurrent(), !Task.isCancelled, result.id == profile?.id else { return nil }
            return result
        } catch {
            guard generation == requestID, sessionIsCurrent(), !Task.isCancelled else { return nil }
            errorMessage = L10n.profileEditSaveFailed
            return nil
        }
    }

    func hasPhoto(_ kind: ProfileImageKind) -> Bool {
        let value = kind == .avatar ? profile?.avatarUrl : profile?.bannerUrl
        guard let value, let url = URL(string: value), url.scheme == "https", url.host != nil else { return false }
        return loadedFields && sessionIsCurrent()
    }

    func remove(kind: ProfileImageKind, refresh: () async -> Void) async -> Bool {
        guard !isBusy, hasPhoto(kind), let removePhoto else { return false }
        let requestID = generation
        removingKind = kind
        uploadError = nil
        defer { if requestID == generation { removingKind = nil } }
        do {
            try await removePhoto(kind)
            guard requestID == generation, sessionIsCurrent(), !Task.isCancelled else { return false }
            await refresh()
            return requestID == generation && sessionIsCurrent() && !Task.isCancelled
        } catch {
            if requestID == generation && sessionIsCurrent() && !Task.isCancelled {
                uploadError = AccountL10n.text("media.failed")
            }
            return false
        }
    }

    /// Loading/encoding is injected by the native PhotosPicker adapter. The busy state
    /// covers that await too, preventing a save or a second picker upload from overlapping.
    func upload(kind: ProfileImageKind, refresh: () async -> Void = {}, loadJPEG: () async throws -> Data) async -> Bool {
        guard kind == .avatar ? canUploadAvatar : canUploadBanner, let uploadPhoto else { return false }
        let requestID = generation
        uploadingKind = kind
        uploadError = nil
        defer { if generation == requestID { uploadingKind = nil } }
        do {
            let data = try await loadJPEG()
            guard generation == requestID, sessionIsCurrent(), !Task.isCancelled else { return false }
            guard !data.isEmpty, data.count <= Self.maxImageBytes else {
                uploadError = data.isEmpty ? L10n.profileEditUploadFailed : L10n.profileEditImageTooLarge
                return false
            }
            try await uploadPhoto(kind, data)
            guard generation == requestID, sessionIsCurrent(), !Task.isCancelled else { return false }
            // Keep the operation busy until the server snapshot is refreshed; an older
            // refresh must not race with a new save and overwrite its profile result.
            await refresh()
            return generation == requestID && sessionIsCurrent() && !Task.isCancelled
        } catch {
            guard generation == requestID, sessionIsCurrent(), !Task.isCancelled else { return false }
            if error.isMissingEndpoint { uploadError = L10n.profileEditUploadUnavailable }
            else if error is ProfilePhotoSizeError { uploadError = L10n.profileEditImageTooLarge }
            else { uploadError = L10n.profileEditUploadFailed }
            return false
        }
    }
}

struct ProfilePhotoSizeError: Error {}
