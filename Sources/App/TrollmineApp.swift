import SwiftUI

@main
struct TrollmineApp: App {
    @StateObject private var coordinator = EngineCoordinator()

    init() {
        if CommandLine.arguments.contains("--helper") {
            // Reserved for persistent socket helper process entry.
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(coordinator: coordinator)
        }
    }
}
