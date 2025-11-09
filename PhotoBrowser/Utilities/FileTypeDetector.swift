import Foundation
import UniformTypeIdentifiers

/// Utility that converts file extensions and UTIs into the `PhotoItem.FileKind` abstraction.
/// The mapping is centralized so additional RAW formats can be added easily.
struct FileTypeDetector {
    private static let rawExtensions: Set<String> = [
        "cr2", "cr3", "nef", "nrw", "arw", "raf", "orf", "rw2", "dng"
    ]

    static func kind(for url: URL) -> PhotoItem.FileKind {
        let ext = url.pathExtension.lowercased()
        if rawExtensions.contains(ext) { return .raw }
        guard let type = UTType(filenameExtension: ext) else { return .other }
        switch type {
        case .jpeg, .heic, .heif: return ext == "heic" ? .heic : .jpeg
        case .png: return .png
        case .tiff: return .tiff
        default:
            if type.conforms(to: .rawImage) { return .raw }
            return .other
        }
    }

    /// Determines whether the file should be considered a supported image for contact sheet purposes.
    static func isSupportedImage(url: URL) -> Bool {
        kind(for: url) != .other
    }
}
