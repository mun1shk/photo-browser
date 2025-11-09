import SwiftUI
import AppKit

struct ThumbnailItemView: View {
    @ObservedObject var photo: PhotoItem
    var isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topLeading) {
                ThumbnailImage(photo: photo)
                    .aspectRatio(3/2, contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        RatingOverlay(rating: photo.rating)
                    }
                    .overlay(alignment: .topTrailing) {
                        if photo.isFlagged {
                            Label("Flagged", systemImage: "flag.fill")
                                .labelStyle(.iconOnly)
                                .padding(6)
                                .background(.ultraThinMaterial, in: Circle())
                                .foregroundStyle(.white)
                                .padding(6)
                        }
                    }

                if photo.hasSidecar {
                    Text("XMP")
                        .font(.caption2)
                        .padding(4)
                        .background(.thinMaterial, in: Capsule())
                        .padding(6)
                }
            }
            .background(Color(nsColor: .windowBackgroundColor))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
            )
            .shadow(radius: isSelected ? 6 : 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(photo.fileName)
                    .font(.callout)
                    .lineLimit(1)
                HStack {
                    Text(photo.kind.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let size = photo.fileSize {
                        Text(Formatters.fileSize.string(fromByteCount: Int64(size)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(6)
        .background(photo.colorLabel == .none ? Color.clear : Color(nsColor: photo.colorLabel.color).opacity(0.2))
        .cornerRadius(8)
    }
}

private struct ThumbnailImage: View {
    @ObservedObject var photo: PhotoItem

    var body: some View {
        if let thumbnail = photo.thumbnail {
            Image(nsImage: thumbnail)
                .resizable()
                .scaledToFill()
        } else if photo.isMissing {
            VStack {
                Image(systemName: "exclamationmark.triangle")
                Text("Missing")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.gray.opacity(0.2))
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gray.opacity(0.1))
        }
    }
}

private struct RatingOverlay: View {
    let rating: Int

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<rating, id: \.self) { _ in
                Image(systemName: "star.fill")
            }
        }
        .font(.caption)
        .padding(4)
        .background(.thinMaterial, in: Capsule())
        .padding(6)
        .opacity(rating == 0 ? 0 : 1)
    }
}
