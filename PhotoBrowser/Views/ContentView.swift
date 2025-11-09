import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @StateObject private var previewViewModel = PreviewViewModel()
    @State private var showingPreview = false

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            VStack(spacing: 0) {
                ToolbarView(showingPreview: $showingPreview, previewViewModel: previewViewModel)
                Divider()
                ThumbnailGridView(previewViewModel: previewViewModel, showingPreview: $showingPreview)
                Divider()
                StatusBarView()
            }
        }
        .sheet(isPresented: $showingPreview) {
            PreviewView(viewModel: previewViewModel, isPresented: $showingPreview)
                .environmentObject(libraryViewModel)
                .frame(minWidth: 960, minHeight: 640)
        }
        .onReceive(NotificationCenter.default.publisher(for: .openPreviewRequested)) { notification in
            let selected = libraryViewModel.selectedPhotos(in: libraryViewModel.displayedPhotos).first
            if let photo = (notification.object as? PhotoItem) ?? selected ?? libraryViewModel.displayedPhotos.first {
                previewViewModel.present(photos: libraryViewModel.displayedPhotos, startingAt: photo)
                showingPreview = true
            }
        }
    }
}

private struct ToolbarView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @Binding var showingPreview: Bool
    var previewViewModel: PreviewViewModel

    var body: some View {
        HStack {
            Button(action: libraryViewModel.chooseFolder) {
                Label("Choose Folder", systemImage: "folder")
            }
            .keyboardShortcut("o", modifiers: [.command])

            if let folder = libraryViewModel.currentFolderURL {
                Text(folder.lastPathComponent)
                    .font(.headline)
                    .lineLimit(1)
            } else {
                Text("No folder selected")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("Sort", selection: $libraryViewModel.sortOrder) {
                ForEach(LibraryViewModel.SortOrder.allCases) { order in
                    Text(order.label).tag(order)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 320)

            Menu {
                Picker("Minimum Rating", selection: $libraryViewModel.filterOptions.minimumRating) {
                    ForEach(0..<6) { rating in
                        if rating == 0 {
                            Text("All Ratings").tag(rating)
                        } else {
                            Text("\(rating)★+").tag(rating)
                        }
                    }
                }

                Toggle("Only Flagged", isOn: $libraryViewModel.filterOptions.showOnlyFlagged)
                Toggle("Only RAW", isOn: $libraryViewModel.filterOptions.showOnlyRaw)
            } label: {
                Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
            }

            Button {
                if let first = libraryViewModel.displayedPhotos.first {
                    previewViewModel.present(photos: libraryViewModel.displayedPhotos, startingAt: first)
                    showingPreview = true
                }
            } label: {
                Label("Preview", systemImage: "magnifyingglass")
            }
            .disabled(libraryViewModel.displayedPhotos.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

private struct StatusBarView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel

    var body: some View {
        HStack {
            Text(libraryViewModel.progressText)
                .font(.footnote)
            Spacer()
            Text("\(libraryViewModel.displayedPhotos.count) of \(libraryViewModel.allPhotos.count) shown")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(6)
        .background(.bar)
    }
}
