import Foundation
import QuickLookThumbnailing
import AppKit

/// Generates thumbnails using QuickLook (which understands RAW) and caches them aggressively.
/// The service is implemented as an `actor` to make concurrent access thread-safe without locking.
actor ThumbnailService {
    static let shared = ThumbnailService()

    private let memoryCache = NSCache<NSURL, NSImage>()
    private let fileManager = FileManager.default
    private let diskCacheURL: URL

    init() {
        memoryCache.countLimit = 512 // Enough for a large grid, automatically prunes least recently used items.
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        diskCacheURL = caches.appendingPathComponent("PhotoBrowserThumbnails", isDirectory: true)
        try? fileManager.createDirectory(at: diskCacheURL, withIntermediateDirectories: true)
    }

    /// Returns a thumbnail for the given url and desired size. The method is cancellable and
    /// caches results both in-memory and on disk for reuse across app launches.
    func thumbnail(for url: URL, size: CGSize, scale: CGFloat = NSScreen.main?.backingScaleFactor ?? 2.0) async -> NSImage? {
        let cacheKey = cacheKey(for: url, size: size, scale: scale)
        if let cached = memoryCache.object(forKey: cacheKey as NSURL) {
            return cached
        }

        if let diskImage = loadFromDisk(cacheKey: cacheKey) {
            memoryCache.setObject(diskImage, forKey: cacheKey as NSURL)
            return diskImage
        }

        guard let generated = await generateThumbnail(url: url, size: size, scale: scale) else {
            return nil
        }

        memoryCache.setObject(generated, forKey: cacheKey as NSURL)
        saveToDisk(image: generated, cacheKey: cacheKey)
        return generated
    }

    private func cacheKey(for url: URL, size: CGSize, scale: CGFloat) -> String {
        let identifier = "\(url.path)@\(Int(size.width))x\(Int(size.height))@\(scale)"
        return identifier.data(using: .utf8)?.base64EncodedString() ?? UUID().uuidString
    }

    private func diskURL(for cacheKey: String) -> URL {
        diskCacheURL.appendingPathComponent(cacheKey + ".png")
    }

    private func loadFromDisk(cacheKey: String) -> NSImage? {
        let url = diskURL(for: cacheKey)
        guard let data = try? Data(contentsOf: url), let image = NSImage(data: data) else { return nil }
        return image
    }

    private func saveToDisk(image: NSImage, cacheKey: String) {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        let url = diskURL(for: cacheKey)
        do {
            try png.write(to: url)
        } catch {
            NSLog("Failed to cache thumbnail to disk: \(error.localizedDescription)")
        }
    }

    private func generateThumbnail(url: URL, size: CGSize, scale: CGFloat) async -> NSImage? {
        await withCheckedContinuation { continuation in
            let request = QLThumbnailGenerator.Request(fileAt: url,
                                                       size: size,
                                                       scale: scale,
                                                       representationTypes: .all)
            let generator = QLThumbnailGenerator.shared
            generator.generateBestRepresentation(for: request) { representation, error in
                if let rep = representation {
                    continuation.resume(returning: rep.nsImage)
                } else {
                    if let error {
                        NSLog("QuickLook thumbnail error: \(error.localizedDescription)")
                    }
                    // Fallback to NSImage init which uses ImageIO. Useful for JPEG/PNG when QuickLook fails.
                    let fallback = NSImage(contentsOf: url)
                    continuation.resume(returning: fallback)
                }
            }
        }
    }
}

private extension QLThumbnailRepresentation {
    var nsImage: NSImage? {
        if let cgImage = self.cgImage {
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        }
        return self.nsImage
    }
}
