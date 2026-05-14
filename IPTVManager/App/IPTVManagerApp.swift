import SwiftUI

@main
struct IPTVManagerApp: App {
    @State private var environment: AppEnvironment

    init() {
        do {
            _environment = State(initialValue: try AppEnvironment.makeDefault())
        } catch {
            fatalError("Failed to initialize AppEnvironment: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(environment)
                .task {
                    await environment.serverController.bootstrapAtLaunch()
                }
        }

        Settings {
            SettingsView()
                .environment(environment)
        }
    }
}
