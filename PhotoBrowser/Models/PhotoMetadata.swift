import Foundation
import CoreGraphics

/// Container for EXIF/IPTC/XMP metadata used throughout the app.
/// Keeping metadata in a dedicated struct rather than directly on `PhotoItem` allows us to
/// replace it wholesale when re-reading sidecar files without invalidating the entire photo model.
struct PhotoMetadata: Codable, Equatable {
    var cameraModel: String?
    var lensModel: String?
    var exposureTime: String?
    var aperture: String?
    var iso: Int?
    var focalLength: String?
    var captureDate: Date?
    var keywords: [String]
    var caption: String?
    var author: String?
    var copyright: String?
    var rating: Int?
    var colorLabel: PhotoItem.ColorLabel?
    var histogram: Histogram?

    /// Minimal histogram information computed from ImageIO. For a production app we could store
    /// channel-specific buckets; here we keep it compact for SwiftUI rendering.
    struct Histogram: Codable, Equatable {
        var luminanceValues: [CGFloat]
        var redValues: [CGFloat]
        var greenValues: [CGFloat]
        var blueValues: [CGFloat]
    }

    static let placeholder = PhotoMetadata(cameraModel: nil,
                                           lensModel: nil,
                                           exposureTime: nil,
                                           aperture: nil,
                                           iso: nil,
                                           focalLength: nil,
                                           captureDate: nil,
                                           keywords: [],
                                           caption: nil,
                                           author: nil,
                                           copyright: nil,
                                           rating: nil,
                                           colorLabel: nil,
                                           histogram: nil)
}
