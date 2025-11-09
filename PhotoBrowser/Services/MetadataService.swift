import Foundation
import ImageIO
import AppKit

/// Reads EXIF/IPTC/XMP information using ImageIO. Expensive parsing is performed off the main thread.
final class MetadataService {
    private let exifDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()

    /// Loads metadata for the provided photo. The method merges information from the file itself
    /// and from an optional sidecar. Ratings and color labels prioritize XMP values because they
    /// are user-editable within this app.
    func loadMetadata(for photo: PhotoItem) async -> PhotoMetadata {
        await Task.detached(priority: .userInitiated) { [weak photo] in
            guard let photo else { return PhotoMetadata.placeholder }
            var metadata = PhotoMetadata.placeholder
            if let source = CGImageSourceCreateWithURL(photo.url as CFURL, nil) {
                let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
                if let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                    metadata.cameraModel = exif[kCGImagePropertyExifCameraOwnerName] as? String ??
                        (properties?[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel] as? String
                    metadata.lensModel = exif[kCGImagePropertyExifLensModel] as? String
                    if let exposure = exif[kCGImagePropertyExifExposureTime] as? Double, exposure > 0 {
                        metadata.exposureTime = "1/\(max(1, Int(round(1.0 / exposure))))"
                    }
                    if let aperture = exif[kCGImagePropertyExifFNumber] as? Double {
                        metadata.aperture = String(format: "f/%.1f", aperture)
                    }
                    if let isoValues = exif[kCGImagePropertyExifISOSpeedRatings] as? [Int] {
                        metadata.iso = isoValues.first
                    }
                    if let focal = exif[kCGImagePropertyExifFocalLength] as? Double {
                        metadata.focalLength = String(format: "%.0fmm", focal)
                    }
                    if let capture = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
                        let isoFormatter = ISO8601DateFormatter()
                        metadata.captureDate = isoFormatter.date(from: capture) ??
                            exifDateFormatter.date(from: capture) ?? metadata.captureDate
                    }
                }

                if let iptc = properties?[kCGImagePropertyIPTCDictionary] as? [CFString: Any] {
                    if let keywords = iptc[kCGImagePropertyIPTCKeywords] as? [String] {
                        metadata.keywords = keywords
                    }
                    metadata.caption = iptc[kCGImagePropertyIPTCCaptionAbstract] as? String
                    metadata.author = iptc[kCGImagePropertyIPTCByline] as? String
                    metadata.copyright = iptc[kCGImagePropertyIPTCCopyrightNotice] as? String
                }

                if let aux = properties?[kCGImagePropertyExifAuxDictionary] as? [CFString: Any],
                   let lens = aux[kCGImagePropertyExifAuxLensModel] as? String {
                    metadata.lensModel = lens
                }

                if let histogram = properties?[kCGImagePropertyHistogramDictionary] as? [CFString: Any] {
                    let luminance = histogram[kCGImagePropertyHistogramBrightness] as? [CGFloat] ?? []
                    let red = histogram[kCGImagePropertyHistogramRed] as? [CGFloat] ?? []
                    let green = histogram[kCGImagePropertyHistogramGreen] as? [CGFloat] ?? []
                    let blue = histogram[kCGImagePropertyHistogramBlue] as? [CGFloat] ?? []
                    metadata.histogram = PhotoMetadata.Histogram(luminanceValues: luminance,
                                                                  redValues: red,
                                                                  greenValues: green,
                                                                  blueValues: blue)
                }
            }

            // Merge sidecar XMP if available. This is intentionally simple: we read key fields only.
            if let sidecarURL = sidecarURL(for: photo.url),
               let sidecarData = try? Data(contentsOf: sidecarURL),
               let sidecar = String(data: sidecarData, encoding: .utf8) {
                metadata.rating = extractXMPValue(tag: "xmp:Rating", from: sidecar).flatMap(Int.init)
                if let label = extractXMPValue(tag: "xmp:Label", from: sidecar) {
                    metadata.colorLabel = PhotoItem.ColorLabel(rawValue: label.lowercased())
                }
            }

            // If the file itself reported IPTC rating, prefer XMP override.
            if metadata.rating == nil, let source = CGImageSourceCreateWithURL(photo.url as CFURL, nil) {
                let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
                if let iptc = properties?[kCGImagePropertyIPTCDictionary] as? [CFString: Any],
                   let rating = iptc[kCGImagePropertyIPTCRating] as? Int {
                    metadata.rating = rating
                }
            }

            return metadata
        }.value
    }

    /// Reads only rating and color information from an XMP sidecar to avoid re-parsing the full metadata.
    func quickRating(from photo: PhotoItem) -> (Int?, PhotoItem.ColorLabel?) {
        guard let sidecarURL = sidecarURL(for: photo.url),
              let sidecarData = try? Data(contentsOf: sidecarURL),
              let sidecar = String(data: sidecarData, encoding: .utf8) else {
            return (nil, nil)
        }
        let rating = extractXMPValue(tag: "xmp:Rating", from: sidecar).flatMap(Int.init)
        let label = extractXMPValue(tag: "xmp:Label", from: sidecar)
        return (rating, label.flatMap { PhotoItem.ColorLabel(rawValue: $0.lowercased()) })
    }

    private func sidecarURL(for url: URL) -> URL? {
        let candidate = url.deletingPathExtension().appendingPathExtension("xmp")
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate : nil
    }

    /// Extremely small helper that finds an XMP tag using naive string matching. Sufficient for sidecar fields
    /// we write ourselves. For broader coverage we would adopt a proper XML parser.
    private func extractXMPValue(tag: String, from xmp: String) -> String? {
        guard let range = xmp.range(of: "<\(tag)>") else { return nil }
        let substring = xmp[range.upperBound...]
        guard let endRange = substring.range(of: "</\(tag)>") else { return nil }
        return String(substring[..<endRange.lowerBound])
    }
}
