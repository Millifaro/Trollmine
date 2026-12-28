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
            let profileOK = await profileStore.prepareProfile(for: deviceInfo) { [weak self] msg in
                self?.log(msg)
            }
            guard profileOK else {
                stage = .failed
                log("No signed profile for \(deviceInfo.machine) / \(deviceInfo.osBuild)")
                return
            }

            stage = .kernelRW
            log("Initializing ANE F2 KRW backend...")
            let krwResult = await Task.detached(priority: .userInitiated) { () -> (Bool, sm_krw_info_t, Bool, UInt32) in
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    return (false, info, false, 0)
                }
                var magic: UInt32 = 0
                let hdrOK = trollmine_krw_verify_header(info.kernel_base, &magic)
                backend.pointee.teardown?()
                return (true, info, hdrOK, magic)
            }.value

            guard krwResult.0 else {
                stage = .failed
                log("KRW initialization failed")
                return
            }
            log(String(format: "KRW ready: kbase=0x%llx slide=0x%llx", krwResult.1.kernel_base, krwResult.1.kernel_slide))
            log(String(format: "Kernel header magic=0x%08x (%@)", krwResult.3, krwResult.2 ? "OK" : "MISMATCH"))

            stage = .postExploit
            log("Post-exploit layer pending (SBX / VFS / RemoteCall)")

            stage = .bootstrap
            _ = bootstrapManager.prepareEnvironment()

            stage = .ready
            log("Layer 1 complete")
        }
    }
}
