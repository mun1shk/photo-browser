import Foundation

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var externalEditorService = ExternalEditorService()

    func addEditor(displayName: String, applicationURL: URL, extensions: [String]) {
        let editor = ExternalEditor(displayName: displayName, applicationURL: applicationURL, supportedExtensions: extensions)
        externalEditorService.add(editor: editor)
    }

    func removeEditor(_ editor: ExternalEditor) {
        externalEditorService.remove(editor: editor)
    }
}
