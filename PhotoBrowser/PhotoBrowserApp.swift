import SwiftUI

@main
struct PhotoBrowserApp: App {
    @StateObject private var libraryViewModel = LibraryViewModel()
    @StateObject private var settingsViewModel = SettingsViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(libraryViewModel)
                .environmentObject(settingsViewModel)
        }
        .commands {
            RatingCommands()
            FlaggingCommands()
            NavigationCommands()
        }

        Settings {
            SettingsView()
                .environmentObject(settingsViewModel)
        }
    }
}
