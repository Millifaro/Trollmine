import Foundation
import SwiftUI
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

enum StepState: Equatable {
    case active
    case done
    case failed
}

struct ProgressStep: Identifiable, Equatable {
    let id = UUID()
    let title: String
    var state: StepState
}

@MainActor
final class EngineCoordinator: ObservableObject {
    @Published var stage: PipelineStage = .idle
    @Published var isRunning = false
    @Published var isJailbroken = false
    @Published var statusText = "Ready to jailbreak"
    @Published var steps: [ProgressStep] = []
    @Published var appliedMask: Int32 = 0
    @Published var logs: [String] = []

    @AppStorage("tweak.fiveIconDock") var tweakFiveIconDock = false
    @AppStorage("tweak.hideLabels") var tweakHideLabels = false
    @AppStorage("tweak.gridSwitcher") var tweakGridSwitcher = false
    @AppStorage("tweak.floatingDock") var tweakFloatingDock = false
    @AppStorage("tweak.debugOverlay") var tweakDebugOverlay = false

    let deviceInfo = DeviceInfo.current()

    private let profileStore = ProfileStore()

    var desiredMask: Int32 {
        var m: Int32 = 0
        if tweakFiveIconDock { m |= (1 << 0) }
        if tweakHideLabels { m |= (1 << 1) }
        if tweakGridSwitcher { m |= (1 << 2) }
        if tweakFloatingDock { m |= (1 << 3) }
        if tweakDebugOverlay { m |= (1 << 4) }
        return m
    }

    var needsRespringToDisable: Bool {
        (appliedMask & ~desiredMask) != 0
    }

    func log(_ message: String) {
        logs.append("[\(stage.rawValue)] \(message)")
    }

    private func beginStep(_ title: String) {
        if let lastIdx = steps.indices.last, steps[lastIdx].state == .active {
            steps[lastIdx].state = .done
        }
        steps.append(ProgressStep(title: title, state: .active))
    }

    private func finishAllSteps(success: Bool) {
        if let lastIdx = steps.indices.last, steps[lastIdx].state == .active {
            steps[lastIdx].state = success ? .done : .failed
        }
    }

    private func currentTweakConfig() -> trollmine_tweak_config_t {
        trollmine_tweak_config_t(
            five_icon_dock: tweakFiveIconDock,
            hide_icon_labels: tweakHideLabels,
            grid_app_switcher: tweakGridSwitcher,
            floating_dock: tweakFloatingDock,
            debug_overlay: tweakDebugOverlay
        )
    }

    func runPipeline(respringOnly: Bool = false) {
        guard !isRunning else { return }
        isRunning = true
        logs.removeAll()
        steps.removeAll()
        statusText = respringOnly ? "Restarting SpringBoard..." : "Preparing Profile"

        let tweakCfg = currentTweakConfig()

        Task {
            defer { isRunning = false }

            stage = .profile
            beginStep("Preparing Profile")
            log("Target: \(deviceInfo.machine) / \(deviceInfo.osBuild)")
            let profileOK = await profileStore.prepareProfile(for: deviceInfo) { [weak self] msg in
                self?.log(msg)
            }
            guard profileOK else {
                stage = .failed
                statusText = "No signed profile for \(deviceInfo.machine)"
                finishAllSteps(success: false)
                log("No signed profile for \(deviceInfo.machine) / \(deviceInfo.osBuild)")
                return
            }

            stage = .kernelRW
            beginStep("Exploiting Kernel (ANE F2)")
            statusText = "Exploiting Kernel (ANE F2)"
            log("Initializing ANE F2 KRW backend...")
            let krwInit = await Task.detached(priority: .userInitiated) { () -> (Bool, sm_krw_info_t, Bool, UInt32) in
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    return (false, info, false, 0)
                }
                var magic: UInt32 = 0
                let hdrOK = trollmine_krw_verify_header(info.kernel_base, &magic)
                return (true, info, hdrOK, magic)
            }.value

            guard krwInit.0 else {
                stage = .failed
                let rc = trollmine_krw_last_error()
                statusText = "Kernel exploit failed (code \(rc))"
                finishAllSteps(success: false)
                log("KRW initialization failed (ds_run rc=\(rc))")
                return
            }
            log(String(format: "KRW ready: kbase=0x%llx slide=0x%llx", krwInit.1.kernel_base, krwInit.1.kernel_slide))
            log(String(format: "Kernel header magic=0x%08x (%@)", krwInit.3, krwInit.2 ? "OK" : "MISMATCH"))

            stage = .postExploit
            beginStep("Escaping Sandbox")
            statusText = "Escaping Sandbox"
            let sbxOK = await Task.detached(priority: .userInitiated) {
                trollmine_pe_escape_sandbox()
            }.value
            log("SBX escape: \(sbxOK ? "OK" : "FAILED")")

            beginStep("Initializing VFS")
            statusText = "Initializing VFS"
            let vfsOK = await Task.detached(priority: .userInitiated) {
                trollmine_pe_init_vfs()
            }.value
            log("VFS init: \(vfsOK ? "OK" : "FAILED")")

            if respringOnly {
                beginStep("Restarting SpringBoard")
                statusText = "Restarting SpringBoard"
                await Task.detached(priority: .userInitiated) {
                    _ = trollmine_pe_respring()
                    trollmine_f2_krw_backend()?.pointee.teardown?()
                }.value
                appliedMask = 0
                stage = .ready
                statusText = "SpringBoard restarted"
                finishAllSteps(success: true)
                log("SpringBoard respring triggered")
                return
            }

            stage = .bootstrap
            beginStep("Staging Bootstrap")
            statusText = "Staging Bootstrap"
            let boot = await Task.detached(priority: .userInitiated) {
                BootstrapManager().stageEnvironment()
            }.value
            log(boot.summary)

            beginStep("Initializing SpringBoard")
            statusText = "Initializing SpringBoard"
            let sbResult = await Task.detached(priority: .userInitiated) { () -> (Int32, Int32) in
                var mask: Int32 = 0
                let pid = trollmine_pe_run_springboard_stage(tweakCfg, &mask)
                trollmine_f2_krw_backend()?.pointee.teardown?()
                return (pid, mask)
            }.value

            appliedMask = sbResult.1
            log(sbResult.0 > 0 ? "SpringBoard RemoteCall getpid=\(sbResult.0) (OK)" : "SpringBoard RemoteCall FAILED (code \(sbResult.0))")

            stage = .ready
            isJailbroken = true
            statusText = "Done"
            finishAllSteps(success: true)
            log("Ready")
        }
    }

    func applyTweaks() {
        guard !isRunning else { return }
        isRunning = true
        statusText = "Applying tweaks..."
        let tweakCfg = currentTweakConfig()

        Task {
            defer { isRunning = false }
            let mask = await Task.detached(priority: .userInitiated) { () -> Int32 in
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    return -1
                }
                _ = trollmine_pe_escape_sandbox()
                var applied: Int32 = 0
                _ = trollmine_pe_run_springboard_stage(tweakCfg, &applied)
                backend.pointee.teardown?()
                return applied
            }.value

            if mask >= 0 {
                appliedMask |= mask
                stage = .ready
                statusText = needsRespringToDisable ? "Respring required to disable" : "Tweaks applied"
            } else {
                stage = .failed
                statusText = "Failed to apply tweaks"
            }
        }
    }

    func installSileo() {
        _ = SileoInstaller.triggerOTAInstall()
    }
}
