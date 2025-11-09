import Foundation
import AppKit

/// Represents a single photo on disk along with the transient state used by the UI.
/// The class is reference-based because the same item is shared across multiple views
/// (grid, preview, inspector) that all need to observe live mutations such as rating updates
/// without copying large structs.
final class PhotoItem: ObservableObject, Identifiable, Hashable {
    enum FileKind: String, Codable {
        case jpeg
        case png
        case heic
        case tiff
        case raw
        case other

        /// Provides a human-friendly label used in the UI and for sorting logic.
        var displayName: String {
            switch self {
            case .jpeg: return "JPEG"
            case .png: return "PNG"
            case .heic: return "HEIC"
            case .tiff: return "TIFF"
            case .raw: return "RAW"
            case .other: return "Other"
            }
        }
    }

    enum ColorLabel: String, CaseIterable, Codable, Identifiable {
        case none
        case red
        case yellow
        case green
        case blue

        var id: String { rawValue }

        /// Photo Mechanic style color names. Mapping is documented so keyboard shortcuts can reference it.
        /// 6 → Red, 7 → Yellow, 8 → Green, 9 → Blue.
        var displayName: String {
            switch self {
            case .none: return "None"
            case .red: return "Red"
            case .yellow: return "Yellow"
            case .green: return "Green"
            case .blue: return "Blue"
            }
        }

        var color: NSColor {
            switch self {
            case .none: return NSColor.clear
            case .red: return NSColor.systemRed
            case .yellow: return NSColor.systemYellow
            case .green: return NSColor.systemGreen
            case .blue: return NSColor.systemBlue
            }
        }
    }

    let id = UUID()
    let url: URL
    let fileName: String
    let kind: FileKind
    let fileSize: UInt64?

    @Published var rating: Int
    @Published var colorLabel: ColorLabel
    @Published var isFlagged: Bool
    @Published var metadata: PhotoMetadata
    @Published var thumbnail: NSImage?
    @Published var isMissing: Bool
    @Published var hasSidecar: Bool

    /// Persisted capture date is used for sorting and is kept separate from the metadata struct
    /// (which can be reloaded asynchronously) to avoid the grid jumping around when metadata is refreshed.
    let captureDate: Date?

    init(url: URL,
         kind: FileKind,
         fileSize: UInt64?,
         captureDate: Date?,
         rating: Int = 0,
         colorLabel: ColorLabel = .none,
         isFlagged: Bool = false,
         metadata: PhotoMetadata = .placeholder,
         thumbnail: NSImage? = nil,
         hasSidecar: Bool = false,
         isMissing: Bool = false) {
        self.url = url
        self.fileName = url.lastPathComponent
        self.kind = kind
        self.fileSize = fileSize
        self.captureDate = captureDate
        self.rating = rating
        self.colorLabel = colorLabel
        self.isFlagged = isFlagged
        self.metadata = metadata
        self.thumbnail = thumbnail
        self.hasSidecar = hasSidecar
        self.isMissing = isMissing
    }

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
