import SwiftUI
import AppKit

struct ThumbnailGridView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var settingsViewModel: SettingsViewModel
    var previewViewModel: PreviewViewModel
    @Binding var showingPreview: Bool

    private let columns = [GridItem(.adaptive(minimum: 180), spacing: 12)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(libraryViewModel.displayedPhotos) { photo in
                    ThumbnailItemView(photo: photo,
                                      isSelected: libraryViewModel.selection.contains(photo.id))
                        .onAppear {
                            libraryViewModel.requestThumbnail(for: photo, targetSize: CGSize(width: 320, height: 320))
                        }
                        .onTapGesture(count: 2) {
                            previewViewModel.present(photos: libraryViewModel.displayedPhotos, startingAt: photo)
                            showingPreview = true
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            let event = NSApp.currentEvent
                            libraryViewModel.handleSelection(of: photo, in: libraryViewModel.displayedPhotos, event: event)
                        }
                        .contextMenu {
                            Button(photo.isFlagged ? "Unflag" : "Flag") {
                                libraryViewModel.toggleFlag(for: [photo])
                            }
                            Divider()
                            ForEach(1..<6) { rating in
                                Button("Set \(rating)★") {
                                    libraryViewModel.updateRating(for: [photo], rating: rating)
                                }
                            }
                            Button("Clear Rating") {
                                libraryViewModel.clearRating(for: [photo])
                            }
                            Divider()
                            Menu("Edit In…") {
                                ForEach(settingsViewModel.externalEditorService.editors) { editor in
                                    Button(editor.displayName) {
                                        do {
                                            try settingsViewModel.externalEditorService.open(photo: photo, with: editor)
                                        } catch {
                                            NSAlert(error: error).runModal()
                                        }
                                    }
                                    .disabled(!editor.supports(photo: photo))
                                }
                            }
                        }
                }
            }
            .padding(12)
        }
    }
}
