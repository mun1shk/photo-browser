import Foundation
import UniformTypeIdentifiers
import AppKit

/// Scans a folder for supported images and builds lightweight `PhotoItem` instances.
/// Heavyweight metadata (EXIF/IPTC) is left for `MetadataService` so scanning can remain IO-bound only.
final class FileScannerService {
    struct ProgressState {
        var indexedCount: Int
        var totalCount: Int
    }

    /// Returns photo items discovered in the folder. The progress handler is invoked off the main thread.
    func scan(folder url: URL,
              progressHandler: @escaping @Sendable (ProgressState) -> Void) async -> [PhotoItem] {
        await Task.detached(priority: .userInitiated) {
            var discovered: [PhotoItem] = []
            let resourceKeys: [URLResourceKey] = [.contentModificationDateKey,
                                                  .creationDateKey,
                                                  .fileSizeKey,
                                                  .isDirectoryKey,
                                                  .nameKey]
            guard let enumerator = FileManager.default.enumerator(at: url,
                                                                  includingPropertiesForKeys: resourceKeys,
                                                                  options: [.skipsHiddenFiles, .skipsPackageDescendants],
                                                                  errorHandler: { fileURL, error in
                                                                      NSLog("Scan error for \(fileURL): \(error.localizedDescription)")
                                                                      return true
                                                                  }) else {
                return []
            }

            var allURLs: [URL] = []
            while let element = enumerator.nextObject() as? URL {
                allURLs.append(element)
            }
            let totalCount = allURLs.count

            for (index, fileURL) in allURLs.enumerated() {
                if Task.isCancelled { break }
                do {
                    let resourceValues = try fileURL.resourceValues(forKeys: Set(resourceKeys))
                    if resourceValues.isDirectory == true { continue }
                    guard FileTypeDetector.isSupportedImage(url: fileURL) else { continue }

                    let kind = FileTypeDetector.kind(for: fileURL)
                    let fileSize = resourceValues.fileSize.map { UInt64($0) }
                    let captureDate = resourceValues.contentModificationDate ?? resourceValues.creationDate
                    let hasSidecar = FileManager.default.fileExists(atPath: fileURL.deletingPathExtension()
                        .appendingPathExtension("xmp").path)

                    let item = PhotoItem(url: fileURL,
                                          kind: kind,
                                          fileSize: fileSize,
                                          captureDate: captureDate,
                                          rating: 0,
                                          colorLabel: .none,
                                          isFlagged: false,
                                          metadata: .placeholder,
                                          thumbnail: nil,
                                          hasSidecar: hasSidecar,
                                          isMissing: false)
                    discovered.append(item)
                } catch {
                    NSLog("Failed to build resource values for \(fileURL): \(error.localizedDescription)")
                }

                if index % 20 == 0 || index == totalCount - 1 {
                    progressHandler(ProgressState(indexedCount: discovered.count, totalCount: totalCount))
                }
            }
            return discovered
        }.value
    }
}
