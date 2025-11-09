import Foundation
import SwiftUI
import AppKit

@MainActor
final class LibraryViewModel: ObservableObject {
    private var selectionAnchor: PhotoItem.ID? = nil

    enum SortOrder: String, CaseIterable, Identifiable {
        case filename
        case captureDate
        case rating
        case color
        case fileType

        var id: String { rawValue }

        var label: String {
            switch self {
            case .filename: return "Filename"
            case .captureDate: return "Capture Date"
            case .rating: return "Rating"
            case .color: return "Color"
            case .fileType: return "File Type"
            }
        }
    }

    struct FilterOptions {
        var minimumRating: Int = 0
        var showOnlyFlagged = false
        var showOnlyRaw = false
    }

    @Published var currentFolderURL: URL?
    @Published var allPhotos: [PhotoItem] = []
    @Published var selection = Set<PhotoItem.ID>()
    @Published var filterOptions = FilterOptions()
    @Published var sortOrder: SortOrder = .captureDate
    @Published var isIndexing = false
    @Published var progressText: String = ""

    private let scanner = FileScannerService()
    private let metadataService = MetadataService()
    private let metadataWriter = MetadataWriter()
    private let thumbnailService = ThumbnailService.shared

    /// Keep references to ongoing tasks so we can cancel them when the folder changes.
    private var thumbnailTasks: [PhotoItem.ID: Task<Void, Never>] = [:]
    private var metadataTasks: [PhotoItem.ID: Task<Void, Never>] = [:]

    var displayedPhotos: [PhotoItem] {
        var items = allPhotos
        if filterOptions.minimumRating > 0 {
            items = items.filter { $0.rating >= filterOptions.minimumRating }
        }
        if filterOptions.showOnlyFlagged {
            items = items.filter { $0.isFlagged }
        }
        if filterOptions.showOnlyRaw {
            items = items.filter { $0.kind == .raw }
        }

        switch sortOrder {
        case .filename:
            items = items.sorted { $0.fileName.localizedCaseInsensitiveCompare($1.fileName) == .orderedAscending }
        case .captureDate:
            items = items.sorted { ($0.captureDate ?? .distantPast) < ($1.captureDate ?? .distantPast) }
        case .rating:
            items = items.sorted { ($0.rating, $0.captureDate ?? .distantPast) > ($1.rating, $1.captureDate ?? .distantPast) }
        case .color:
            items = items.sorted { $0.colorLabel.rawValue < $1.colorLabel.rawValue }
        case .fileType:
            items = items.sorted { $0.kind.displayName < $1.kind.displayName }
        }
        return items
    }

    func chooseFolder() {
        // macOS sandbox note: if sandboxing is enabled, persist security-scoped bookmarks for user-selected folders.
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { await self?.loadFolder(url) }
        }
    }

    func loadFolder(_ url: URL) async {
        cancelInFlightWork()
        isIndexing = true
        progressText = "Indexing..."
        currentFolderURL = url
        allPhotos.removeAll()

        let photos = await scanner.scan(folder: url) { [weak self] progress in
            Task { @MainActor in
                self?.progressText = "Indexed \(progress.indexedCount) of \(progress.totalCount)"
            }
        }

        let metadataService = self.metadataService
        allPhotos = photos
        selection.removeAll()
        progressText = "Loading metadata…"

        for photo in photos {
            enqueueMetadataLoad(for: photo, metadataService: metadataService)
        }

        isIndexing = false
        progressText = "Loaded \(photos.count) photos"
    }

    private func enqueueMetadataLoad(for photo: PhotoItem, metadataService: MetadataService) {
        metadataTasks[photo.id]?.cancel()
        metadataTasks[photo.id] = Task.detached { [weak photo] in
            guard let photo else { return }
            let metadata = await metadataService.loadMetadata(for: photo)
            await MainActor.run {
                photo.metadata = metadata
                if let rating = metadata.rating {
                    photo.rating = rating
                }
                if let label = metadata.colorLabel {
                    photo.colorLabel = label
                }
            }
        }
    }

    func requestThumbnail(for photo: PhotoItem, targetSize: CGSize) {
        if photo.thumbnail != nil { return }
        thumbnailTasks[photo.id]?.cancel()
        thumbnailTasks[photo.id] = Task.detached { [weak photo] in
            guard let photo else { return }
            let image = await thumbnailService.thumbnail(for: photo.url, size: targetSize)
            await MainActor.run {
                if let image {
                    photo.thumbnail = image
                    photo.isMissing = false
                } else {
                    photo.thumbnail = nil
                    photo.isMissing = true
                }
            }
        }
    }

    func cancelInFlightWork() {
        thumbnailTasks.values.forEach { $0.cancel() }
        metadataTasks.values.forEach { $0.cancel() }
        thumbnailTasks.removeAll()
        metadataTasks.removeAll()
    }

    func updateRating(for photos: [PhotoItem], rating: Int) {
        for photo in photos {
            photo.rating = rating
            Task {
                try? await metadataWriter.persist(photo: photo, rating: rating, colorLabel: nil, flagged: nil)
            }
        }
    }

    func clearRating(for photos: [PhotoItem]) {
        for photo in photos {
            photo.rating = 0
            Task {
                try? await metadataWriter.persist(photo: photo, rating: 0, colorLabel: nil, flagged: nil)
            }
        }
    }

    func updateColorLabel(for photos: [PhotoItem], label: PhotoItem.ColorLabel) {
        for photo in photos {
            photo.colorLabel = label
            Task {
                try? await metadataWriter.persist(photo: photo, rating: nil, colorLabel: label, flagged: nil)
            }
        }
    }

    func toggleFlag(for photos: [PhotoItem]) {
        for photo in photos {
            photo.isFlagged.toggle()
            let flagged = photo.isFlagged
            Task {
                try? await metadataWriter.persist(photo: photo, rating: nil, colorLabel: nil, flagged: flagged)
            }
        }
    }

    func handleSelection(of item: PhotoItem, in displayed: [PhotoItem], event: NSEvent?) {
        let command = event?.modifierFlags.contains(.command) ?? false
        let shift = event?.modifierFlags.contains(.shift) ?? false
        if command {
            if selection.contains(item.id) {
                selection.remove(item.id)
            } else {
                selection.insert(item.id)
            }
            selectionAnchor = item.id
            return
        }
        if shift, let anchor = selectionAnchor,
           let start = displayed.firstIndex(where: { $0.id == anchor }),
           let end = displayed.firstIndex(where: { $0.id == item.id }) {
            let range = start <= end ? start...end : end...start
            let ids = range.map { displayed[$0].id }
            selection = Set(ids)
            selectionAnchor = item.id
            return
        }
        selection = Set([item.id])
        selectionAnchor = item.id
    }

    func selectedPhotos(in displayed: [PhotoItem]) -> [PhotoItem] {
        displayed.filter { selection.contains($0.id) }
    }

    /// Invoked by keyboard commands. When nothing is selected we apply the change to the focused item (first displayed).
    func applyRating(_ rating: Int) {
        let photos = selectedPhotos(in: displayedPhotos)
        if photos.isEmpty, let first = displayedPhotos.first {
            updateRating(for: [first], rating: rating)
        } else {
            updateRating(for: photos, rating: rating)
        }
    }

    func applyColorShortcut(_ index: Int) {
        let labels: [PhotoItem.ColorLabel] = [.red, .yellow, .green, .blue]
        guard index >= 0, index < labels.count else { return }
        let label = labels[index]
        let photos = selectedPhotos(in: displayedPhotos)
        if photos.isEmpty, let first = displayedPhotos.first {
            updateColorLabel(for: [first], label: label)
        } else {
            updateColorLabel(for: photos, label: label)
        }
    }

    func applyFlagToggle() {
        let photos = selectedPhotos(in: displayedPhotos)
        if photos.isEmpty, let first = displayedPhotos.first {
            toggleFlag(for: [first])
        } else {
            toggleFlag(for: photos)
        }
    }
}
