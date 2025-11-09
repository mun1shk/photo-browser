import SwiftUI

struct MetadataInspectorView: View {
    @ObservedObject var photo: PhotoItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(photo.fileName)
                    .font(.headline)
                    .textSelection(.enabled)

                if let histogram = photo.metadata.histogram {
                    HistogramView(histogram: histogram)
                        .frame(height: 120)
                }

                GroupBox("Technical") {
                    MetadataRow(title: "Camera", value: photo.metadata.cameraModel)
                    MetadataRow(title: "Lens", value: photo.metadata.lensModel)
                    MetadataRow(title: "Exposure", value: formattedExposure)
                    MetadataRow(title: "ISO", value: photo.metadata.iso.map { "ISO \($0)" })
                    MetadataRow(title: "Focal", value: photo.metadata.focalLength)
                }

                GroupBox("IPTC") {
                    MetadataRow(title: "Caption", value: photo.metadata.caption)
                    MetadataRow(title: "Keywords", value: photo.metadata.keywords.joined(separator: ", "))
                    MetadataRow(title: "Author", value: photo.metadata.author)
                    MetadataRow(title: "Copyright", value: photo.metadata.copyright)
                }

                if let captureDate = photo.metadata.captureDate ?? photo.captureDate {
                    GroupBox("Capture Date") {
                        MetadataRow(title: "", value: Formatters.captureDate.string(from: captureDate))
                    }
                }

                Spacer(minLength: 20)

                Text("Tip: extend this inspector to show QuickLook previews for unsupported RAW files by embedding QLPreviewView here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }

    private var formattedExposure: String? {
        switch (photo.metadata.exposureTime, photo.metadata.aperture) {
        case let (time?, aperture?):
            return "\(time)  \(aperture)"
        case let (time?, nil):
            return time
        case let (nil, aperture?):
            return aperture
        default:
            return nil
        }
    }
}

private struct MetadataRow: View {
    var title: String
    var value: String?

    var body: some View {
        HStack(alignment: .top) {
            if !title.isEmpty {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(value ?? "—")
                .font(.caption)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

private struct HistogramView: View {
    var histogram: PhotoMetadata.Histogram

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let width = size.width
                let height = size.height

                func path(for values: [CGFloat], color: Color) -> Path {
                    guard !values.isEmpty else { return Path() }
                    let step = width / CGFloat(values.count)
                    var path = Path()
                    for (index, value) in values.enumerated() {
                        let x = CGFloat(index) * step
                        let y = height - (CGFloat(value) * height)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    return path
                }

                let luminancePath = path(for: histogram.luminanceValues, color: .white)
                context.stroke(luminancePath, with: .color(.white.opacity(0.7)), lineWidth: 1)
                context.stroke(path(for: histogram.redValues, color: .red), with: .color(.red.opacity(0.7)), lineWidth: 1)
                context.stroke(path(for: histogram.greenValues, color: .green), with: .color(.green.opacity(0.7)), lineWidth: 1)
                context.stroke(path(for: histogram.blueValues, color: .blue), with: .color(.blue.opacity(0.7)), lineWidth: 1)
            }
            .background(Color.black.opacity(0.8))
            .cornerRadius(6)
        }
    }
}
