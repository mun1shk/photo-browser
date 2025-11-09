import SwiftUI
import AppKit

struct PreviewView: View {
    @EnvironmentObject private var libraryViewModel: LibraryViewModel
    @EnvironmentObject private var settingsViewModel: SettingsViewModel
    @ObservedObject var viewModel: PreviewViewModel
    @Binding var isPresented: Bool

    @State private var magnification: CGFloat = 1.0
    @State private var fitScale: CGFloat = 1.0
    @State private var lastMagnification: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 0) {
            previewToolbar
            Divider()
            HStack(spacing: 0) {
                previewArea
                Divider()
                if let photo = viewModel.currentPhoto {
                    MetadataInspectorView(photo: photo)
                        .frame(width: 280)
                } else {
                    Text("No photo selected")
                        .frame(width: 280)
                }
            }
        }
        .onAppear {
            viewModel.loadFullResolution()
            lastMagnification = magnification
        }
        .onDisappear {
            magnification = 1.0
            fitScale = 1.0
            lastMagnification = 1.0
        }
        .background(.regularMaterial)
        // Future enhancement: to implement a side-by-side compare loupe, wrap `previewArea` in an HStack with another
        // instance of `PreviewArea` bound to a secondary `PreviewViewModel`.
    }

    private var previewToolbar: some View {
        HStack {
            Button(action: viewModel.goPrevious) {
                Label("Previous", systemImage: "chevron.left")
            }
            .keyboardShortcut(.leftArrow, modifiers: [])
            .disabled(viewModel.currentIndex == 0)

            Button(action: viewModel.goNext) {
                Label("Next", systemImage: "chevron.right")
            }
            .keyboardShortcut(.rightArrow, modifiers: [])
            .disabled(viewModel.currentIndex + 1 >= viewModel.orderedPhotos.count)

            Divider()

            if let photo = viewModel.currentPhoto {
                RatingControl(rating: photo.rating) { newRating in
                    libraryViewModel.updateRating(for: [photo], rating: newRating)
                }

                ColorLabelControl(selectedLabel: photo.colorLabel) { label in
                    libraryViewModel.updateColorLabel(for: [photo], label: label)
                }

                Button {
                    libraryViewModel.toggleFlag(for: [photo])
                } label: {
                    Label(photo.isFlagged ? "Unflag" : "Flag", systemImage: photo.isFlagged ? "flag.fill" : "flag")
                }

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

            Divider()

            Button("Fit") {
                magnification = 1.0
                lastMagnification = 1.0
            }
            Button("100%") {
                if fitScale > 0.0 {
                    magnification = max(1.0 / fitScale, 1.0)
                    lastMagnification = magnification
                }
            }
            Slider(value: Binding(get: {
                magnification
            }, set: { newValue in
                magnification = newValue
                lastMagnification = newValue
            }), in: 0.25...max(4.0, 1.0 / fitScale * 2.0))
                .frame(width: 160)

            Spacer()

            Button("Close") { isPresented = false }
                .keyboardShortcut(.escape, modifiers: [])
        }
        .padding()
        .background(.bar)
    }

    private var previewArea: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                if let image = viewModel.previewImage {
                    let baseScale = min(geometry.size.width / image.size.width,
                                        geometry.size.height / image.size.height)
                    DispatchQueue.main.async {
                        fitScale = max(baseScale, 0.01)
                    }
                    let displayScale = baseScale * magnification
                    ScrollView([.vertical, .horizontal]) {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: image.size.width * displayScale,
                                   height: image.size.height * displayScale)
                            .gesture(MagnificationGesture()
                                .onChanged { value in
                                    magnification = max(0.25, min(8.0, lastMagnification * value))
                                }
                                .onEnded { _ in
                                    lastMagnification = magnification
                                })
                    }
                } else {
                    VStack {
                        ProgressView()
                        Text("Loading preview…")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct RatingControl: View {
    var rating: Int
    var onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1..<6) { value in
                Button(action: { onChange(value) }) {
                    Image(systemName: value <= rating ? "star.fill" : "star")
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct ColorLabelControl: View {
    var selectedLabel: PhotoItem.ColorLabel
    var onChange: (PhotoItem.ColorLabel) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(PhotoItem.ColorLabel.allCases.filter { $0 != .none }) { label in
                Button(action: { onChange(label) }) {
                    Circle()
                        .fill(Color(nsColor: label.color))
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle().stroke(Color.white, lineWidth: label == selectedLabel ? 2 : 0)
                        )
                }
                .buttonStyle(.plain)
            }
            Button("Clear") { onChange(.none) }
        }
    }
}
