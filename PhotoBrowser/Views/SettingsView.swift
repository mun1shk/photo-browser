import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var settingsViewModel: SettingsViewModel
    @State private var showingFilePicker = false
    @State private var newEditorName = ""
    @State private var selectedAppURL: URL?
    @State private var supportedExtensions = ""

    var body: some View {
        VStack(alignment: .leading) {
            Text("External Editors")
                .font(.title2)

            List {
                ForEach(settingsViewModel.externalEditorService.editors) { editor in
                    VStack(alignment: .leading) {
                        Text(editor.displayName)
                        Text(editor.applicationURL.path)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !editor.supportedExtensions.isEmpty {
                            Text("Supports: \(editor.supportedExtensions.joined(separator: ", "))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .contextMenu {
                        Button("Remove") {
                            settingsViewModel.removeEditor(editor)
                        }
                    }
                }
            }

            Divider().padding(.vertical)

            VStack(alignment: .leading, spacing: 8) {
                Text("Add Editor")
                    .font(.headline)
                TextField("Display Name", text: $newEditorName)
                HStack {
                    Text(selectedAppURL?.lastPathComponent ?? "Choose Application…")
                    Spacer()
                    Button("Browse") {
                        showingFilePicker = true
                    }
                }
                TextField("Extensions (comma separated, optional)", text: $supportedExtensions)
                Button("Add") {
                    guard let appURL = selectedAppURL else { return }
                    let extensions = supportedExtensions.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    settingsViewModel.addEditor(displayName: newEditorName.isEmpty ? appURL.deletingPathExtension().lastPathComponent : newEditorName,
                                                applicationURL: appURL,
                                                extensions: extensions)
                    newEditorName = ""
                    supportedExtensions = ""
                    selectedAppURL = nil
                }
                .disabled(selectedAppURL == nil)
            }

            Spacer()
        }
        .padding(20)
        .fileImporter(isPresented: $showingFilePicker, allowedContentTypes: [.application]) { result in
            if case let .success(url) = result {
                selectedAppURL = url
            }
        }
        .frame(width: 480, height: 400)
    }
}
