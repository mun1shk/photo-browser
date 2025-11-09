import Foundation
import AppKit

@MainActor
final class PreviewViewModel: ObservableObject {
    @Published var orderedPhotos: [PhotoItem] = []
    @Published var currentIndex: Int = 0
    @Published var previewImage: NSImage?
    @Published var zoomScale: CGFloat = 1.0

    private var fullSizeTask: Task<Void, Never>?

    var currentPhoto: PhotoItem? {
        guard orderedPhotos.indices.contains(currentIndex) else { return nil }
        return orderedPhotos[currentIndex]
    }

    func present(photos: [PhotoItem], startingAt photo: PhotoItem) {
        orderedPhotos = photos
        currentIndex = photos.firstIndex(of: photo) ?? 0
        zoomScale = 1.0
        loadFullResolution()
    }

    func goNext() {
        guard currentIndex + 1 < orderedPhotos.count else { return }
        currentIndex += 1
        zoomScale = 1.0
        loadFullResolution()
    }

    func goPrevious() {
        guard currentIndex - 1 >= 0 else { return }
        currentIndex -= 1
        zoomScale = 1.0
        loadFullResolution()
    }

    func loadFullResolution() {
        guard let photo = currentPhoto else { return }
        fullSizeTask?.cancel()
        fullSizeTask = Task.detached { [weak photo] in
            guard let photo else { return }
            // For RAW files QuickLook can supply a high quality image via NSImage.
            let image = NSImage(contentsOf: photo.url)
            await MainActor.run {
                self.previewImage = image
            }
        }
    }

    func zoomToFit() {
        zoomScale = 1.0
    }

    func zoomToHundred() {
        zoomScale = 1.0
        // The view interprets scale differently; 1.0 indicates 100%. Additional zoom is user-driven.
    }
}
