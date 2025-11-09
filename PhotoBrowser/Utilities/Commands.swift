import SwiftUI

struct RatingCommands: Commands {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel

    private var colorLabelPairs: [(offset: Int, element: PhotoItem.ColorLabel)] {
        Array(PhotoItem.ColorLabel.allCases.filter { $0 != .none }.enumerated())
    }

    var body: some Commands {
        CommandMenu("Rating") {
            ForEach(1..<6) { rating in
                Button("Set \(rating) Star") {
                    libraryViewModel.applyRating(rating)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(rating)")))
            }
            Button("Clear Rating") {
                libraryViewModel.clearRating(for: libraryViewModel.selectedPhotos(in: libraryViewModel.displayedPhotos))
            }
            .keyboardShortcut("0")

            Divider()

            ForEach(colorLabelPairs, id: \\.element.id) { pair in
                Button("Label: \(pair.element.displayName)") {
                    libraryViewModel.applyColorShortcut(pair.offset)
                }
                .keyboardShortcut(KeyEquivalent(Character("\(pair.offset + 6)")))
            }
        }
    }
}

struct FlaggingCommands: Commands {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel

    var body: some Commands {
        CommandMenu("Flag") {
            Button("Toggle Flag") {
                libraryViewModel.applyFlagToggle()
            }
            .keyboardShortcut("p")
            Button("Toggle Flag (F)") {
                libraryViewModel.applyFlagToggle()
            }
            .keyboardShortcut("f")
        }
    }
}

struct NavigationCommands: Commands {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel

    var body: some Commands {
        CommandMenu("Navigate") {
            Button("Open Preview") {
                let target = libraryViewModel.selectedPhotos(in: libraryViewModel.displayedPhotos).first ?? libraryViewModel.displayedPhotos.first
                if let first = target {
                    NotificationCenter.default.post(name: .openPreviewRequested, object: first)
                }
            }
            .keyboardShortcut(.space, modifiers: [])
        }
    }
}

extension Notification.Name {
    static let openPreviewRequested = Notification.Name("OpenPreviewRequested")
}
