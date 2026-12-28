import Foundation
import UIKit

enum PipelineStage: String {
    case idle = "Idle"
    case profile = "Profile"
    case kernelRW = "Kernel R/W"
    case postExploit = "Post-Exploit"
    case bootstrap = "Bootstrap"
    case failed = "Failed"
    case ready = "Ready"
}

struct DeviceInfo {
    let machine: String
    let osBuild: String

    static func current() -> DeviceInfo {
        var sysinfo = utsname()
        uname(&sysinfo)
        let machine = withUnsafePointer(to: &sysinfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        let build = sysctlString("kern.osversion") ?? UIDevice.current.systemVersion
        return DeviceInfo(machine: machine, osBuild: build)
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: Int(size))
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
}

@MainActor
final class EngineCoordinator: ObservableObject {
    @Published var stage: PipelineStage = .idle
    @Published var isRunning = false
    @Published var logs: [String] = []
    let deviceInfo = DeviceInfo.current()

    private let profileStore = ProfileStore()
    private let bootstrapManager = BootstrapManager()

    func log(_ message: String) {
        logs.append("[\(stage.rawValue)] \(message)")
    }

    func runPipeline() {
        guard !isRunning else { return }
        isRunning = true
        logs.removeAll()

        Task {
            defer { isRunning = false }

            stage = .profile
            log("Target: \(deviceInfo.machine) / \(deviceInfo.osBuild)")
            guard await profileStore.prepareProfile(for: deviceInfo) else {
                stage = .failed
                log("No profile backend attached yet")
                return
            }

            stage = .kernelRW
            log("Waiting for KRW backend...")

            stage = .postExploit
            log("Waiting for SBX / VFS / RemoteCall...")

            stage = .bootstrap
            _ = bootstrapManager.prepareEnvironment()

            stage = .ready
            log("Pipeline complete")
        }
    }
}
