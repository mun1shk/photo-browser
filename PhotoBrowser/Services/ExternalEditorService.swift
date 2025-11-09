import Foundation
import AppKit

/// Manages user-configured external editors. Settings are persisted in UserDefaults so the list survives restarts.
final class ExternalEditorService: ObservableObject {
    @Published private(set) var editors: [ExternalEditor]
    private let defaultsKey = "ExternalEditors"

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode([ExternalEditor].self, from: data) {
            editors = decoded
        } else {
            editors = []
        }
    }

    func add(editor: ExternalEditor) {
        editors.append(editor)
        persist()
    }

    func update(editor: ExternalEditor) {
        guard let index = editors.firstIndex(where: { $0.id == editor.id }) else { return }
        editors[index] = editor
        persist()
    }

    func remove(editor: ExternalEditor) {
        editors.removeAll { $0.id == editor.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(editors) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    func editor(for id: ExternalEditor.ID) -> ExternalEditor? {
        editors.first { $0.id == id }
    }

    func open(photo: PhotoItem, with editor: ExternalEditor) throws {
        guard editor.supports(photo: photo) else {
            throw NSError(domain: "PhotoBrowser", code: 1, userInfo: [NSLocalizedDescriptionKey: "Editor does not support this file type."])
        }
        try NSWorkspace.shared.open([photo.url], withApplicationAt: editor.applicationURL,
                                     options: [],
                                     configuration: [:])
    }
}
