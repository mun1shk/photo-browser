import Foundation

/// Writes star ratings, color labels, and pick flags into XMP sidecar files. The XML we generate
/// follows Adobe's XMP specification so the information round-trips with Lightroom/Capture One.
final class MetadataWriter {
    enum MetadataWriterError: Error {
        case unableToCreateSidecar
        case invalidXML
    }

    /// Persists the provided rating/label information. Fields set to nil are left untouched.
    /// - Important: Writing is dispatched to a background queue to avoid blocking the UI thread.
    func persist(photo: PhotoItem,
                 rating: Int?,
                 colorLabel: PhotoItem.ColorLabel?,
                 flagged: Bool?) async throws {
        try await Task.detached(priority: .utility) {
            let sidecarURL = photo.url.deletingPathExtension().appendingPathExtension("xmp")
            let data: Data
            if FileManager.default.fileExists(atPath: sidecarURL.path) {
                data = try Data(contentsOf: sidecarURL)
            } else {
                // Minimal boilerplate for an XMP packet containing an empty rdf:Description block.
                let template = """
                <?xpacket begin=\"\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>
                <x:xmpmeta xmlns:x=\"adobe:ns:meta/\">
                  <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">
                    <rdf:Description rdf:about=\"\"
                        xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\"
                        xmlns:photoshop=\"http://ns.adobe.com/photoshop/1.0/\"
                        xmlns:xmpMM=\"http://ns.adobe.com/xap/1.0/mm/\">
                    </rdf:Description>
                  </rdf:RDF>
                </x:xmpmeta>
                <?xpacket end=\"w\"?>
                """
                guard let templateData = template.data(using: .utf8) else { throw MetadataWriterError.unableToCreateSidecar }
                data = templateData
            }

            // Use XMLDocument to surgically update fields we own. This avoids nuking keywords/captions set elsewhere.
            guard let document = try? XMLDocument(data: data) else { throw MetadataWriterError.invalidXML }
            guard let description = document.nodes(forXPath: "//rdf:Description").first as? XMLElement else {
                throw MetadataWriterError.invalidXML
            }

            func setValue(_ value: String?, forTag tag: String, namespace: String) {
                guard let value else { return }
                if let existing = description.elements(forName: tag).first {
                    existing.stringValue = value
                } else {
                    let element = XMLElement(name: tag, stringValue: value)
                    element.addNamespace(XMLNode.namespace(withName: "xmp", stringValue: namespace) as! XMLNode)
                    description.addChild(element)
                }
            }

            if let rating {
                setValue("\(rating)", forTag: "xmp:Rating", namespace: "http://ns.adobe.com/xap/1.0/")
            }

            if let colorLabel, colorLabel != .none {
                setValue(colorLabel.displayName, forTag: "xmp:Label", namespace: "http://ns.adobe.com/xap/1.0/")
            } else if colorLabel == .none {
                // Remove existing label when cleared.
                description.elements(forName: "xmp:Label").forEach { $0.detach() }
            }

            if let flagged {
                // We use the Photo Mechanic convention of storing a pick flag as photoshop:Urgency.
                // Future extension: add lr:Pick or other vendor-specific tags.
                let value = flagged ? "1" : "0"
                if let existing = description.elements(forName: "photoshop:Urgency").first {
                    existing.stringValue = value
                } else {
                    let element = XMLElement(name: "photoshop:Urgency", stringValue: value)
                    element.addNamespace(XMLNode.namespace(withName: "photoshop",
                                                            stringValue: "http://ns.adobe.com/photoshop/1.0/") as! XMLNode)
                    description.addChild(element)
                }
            }

            let xmlData = document.xmlData(options: [.nodePrettyPrint])
            do {
                try xmlData.write(to: sidecarURL)
            } catch {
                throw MetadataWriterError.unableToCreateSidecar
            }
        }.value
    }
}

/// Notes for future enhancements:
///  - To add batch rename support, extend this writer to manipulate `dc:title` and update file names on disk.
///  - To ingest/copy on import, create a dedicated service that copies source files to a managed library directory
///    before invoking this writer. The XMP path resolution already assumes sidecars live next to the originals.
///  - IPTC templates can be layered by pre-loading XML fragments and merging them here prior to saving.
///  - Multi-card ingest (a Photo Mechanic feature) could loop over removable volumes, invoking the same writer per file.
