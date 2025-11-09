import Foundation

/// Represents a user-configured external editor that can receive photo URLs.
struct ExternalEditor: Identifiable, Codable, Hashable {
    var id: UUID
    var displayName: String
    var applicationURL: URL
    var supportedExtensions: [String]

    init(id: UUID = UUID(), displayName: String, applicationURL: URL, supportedExtensions: [String]) {
        self.id = id
        self.displayName = displayName
        self.applicationURL = applicationURL
        self.supportedExtensions = supportedExtensions.map { $0.lowercased() }
    }

    /// Checks whether the given photo can be opened in this editor based on file extension.
    func supports(photo: PhotoItem) -> Bool {
        guard !supportedExtensions.isEmpty else { return true }
        let ext = photo.url.pathExtension.lowercased()
        return supportedExtensions.contains(ext)
    }
}
