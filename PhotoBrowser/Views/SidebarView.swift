import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @State private var recentFolders: [URL] = []

    var body: some View {
        List(selection: Binding.constant<URL?>(nil)) {
            Section("Quick Access") {
                Button {
                    open(url: FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first)
                } label: {
                    Label("Pictures", systemImage: "photo.on.rectangle")
                }
                Button {
                    open(url: FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first)
                } label: {
                    Label("Downloads", systemImage: "square.and.arrow.down")
                }
                Button {
                    open(url: FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first)
                } label: {
                    Label("Desktop", systemImage: "desktopcomputer")
                }
            }

            if !recentFolders.isEmpty {
                Section("Recent") {
                    ForEach(recentFolders, id: \.self) { folder in
                        Button {
                            open(url: folder)
                        } label: {
                            Text(folder.lastPathComponent)
                        }
                    }
                }
            }
        }
        .onChange(of: libraryViewModel.currentFolderURL) { _, newValue in
            guard let folder = newValue else { return }
            if !recentFolders.contains(folder) {
                recentFolders.insert(folder, at: 0)
            }
            if recentFolders.count > 10 {
                recentFolders.removeLast()
            }
        }
    }

    private func open(url: URL?) {
        guard let url else { return }
        Task { await libraryViewModel.loadFolder(url) }
    }
}
