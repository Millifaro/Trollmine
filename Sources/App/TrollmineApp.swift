import SwiftUI
import UIKit

@main
struct TrollmineApp: App {
    @StateObject private var coordinator = EngineCoordinator()

    init() {
        if CommandLine.arguments.contains("--helper") {
            // Reserved for persistent socket helper process entry.
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { _ in
            trollmine_f2_krw_backend()?.pointee.teardown?()
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(coordinator: coordinator)
        }
    }
}
