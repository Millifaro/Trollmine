import Foundation
import SwiftUI
import UIKit
import CoreMotion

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
    @Published var gravitonArmed = false
    @Published var gravitonActive = false

    @AppStorage("tweak.fiveIconDock") var tweakFiveIconDock = false
    @AppStorage("tweak.hideLabels") var tweakHideLabels = false
    @AppStorage("tweak.gridSwitcher") var tweakGridSwitcher = false
    @AppStorage("tweak.floatingDock") var tweakFloatingDock = false
    @AppStorage("tweak.debugOverlay") var tweakDebugOverlay = false

    let deviceInfo = DeviceInfo.current()

    private let profileStore = ProfileStore()
    private let motionManager = CMMotionManager()
    private let gravityQueue = DispatchQueue(label: "trollmine.gravity", qos: .userInitiated)
    private var gravityKrwActive = false
    private var gravityStarting = false
    private var lastShakeTime: TimeInterval = 0
    private var lastTiltUpdate: TimeInterval = 0
    private var bgTaskId: UIBackgroundTaskIdentifier = .invalid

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

        if !respringOnly {
            // Avoid re-triggering iOS 27 SpringBoard crashes from previously saved experimental toggles.
            tweakHideLabels = false
            tweakGridSwitcher = false
            tweakFloatingDock = false
            tweakDebugOverlay = false
        }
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

            let runResult = await Task.detached(priority: .userInitiated) { () -> (Bool, sm_krw_info_t, Bool, UInt32, Bool, Bool, Int32, Int32, BootstrapResult?) in
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    return (false, info, false, 0, false, false, -1, 0, nil)
                }
                var magic: UInt32 = 0
                let hdrOK = trollmine_krw_verify_header(info.kernel_base, &magic)

                await MainActor.run {
                    self.stage = .postExploit
                    self.beginStep("Escaping Sandbox")
                    self.statusText = "Escaping Sandbox"
                }
                let sbxOK = trollmine_pe_escape_sandbox()

                await MainActor.run {
                    self.beginStep("Initializing VFS")
                    self.statusText = "Initializing VFS"
                }
                let vfsOK = trollmine_pe_init_vfs()

                if respringOnly {
                    await MainActor.run {
                        self.beginStep("Restarting SpringBoard")
                        self.statusText = "Restarting SpringBoard"
                    }
                    _ = trollmine_pe_respring()
                    backend.pointee.teardown?()
                    return (true, info, hdrOK, magic, sbxOK, vfsOK, 0, 0, nil)
                }

                await MainActor.run {
                    self.stage = .bootstrap
                    self.beginStep("Staging Bootstrap")
                    self.statusText = "Staging Bootstrap"
                }
                let boot = BootstrapManager().stageEnvironment()

                await MainActor.run {
                    self.beginStep("Initializing SpringBoard")
                    self.statusText = "Initializing SpringBoard"
                }
                var appliedMask: Int32 = 0
                let sbPid = trollmine_pe_run_springboard_stage(tweakCfg, &appliedMask)

                backend.pointee.teardown?()
                return (true, info, hdrOK, magic, sbxOK, vfsOK, sbPid, appliedMask, boot)
            }.value

            guard runResult.0 else {
                stage = .failed
                let rc = trollmine_krw_last_error()
                statusText = "Kernel exploit failed (code \(rc))"
                finishAllSteps(success: false)
                log("KRW initialization failed (ds_run rc=\(rc))")
                return
            }
            log(String(format: "KRW ready: kbase=0x%llx slide=0x%llx", runResult.1.kernel_base, runResult.1.kernel_slide))
            log(String(format: "Kernel header magic=0x%08x (%@)", runResult.3, runResult.2 ? "OK" : "MISMATCH"))
            log("SBX escape: \(runResult.4 ? "OK" : "FAILED")")
            log("VFS init: \(runResult.5 ? "OK" : "FAILED")")

            if respringOnly {
                appliedMask = 0
                stage = .ready
                statusText = "SpringBoard restarted"
                finishAllSteps(success: true)
                log("SpringBoard respring triggered")
                return
            }

            if let boot = runResult.8 {
                log(boot.summary)
            }
            appliedMask = runResult.7
            log(runResult.6 > 0 ? "SpringBoard RemoteCall getpid=\(runResult.6) (OK)" : "SpringBoard RemoteCall FAILED (code \(runResult.6))")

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

    func setGravitonArmed(_ armed: Bool) {
        if armed {
            armGraviton()
        } else {
            stopGraviton()
        }
    }

    private func armGraviton() {
        guard !gravitonArmed else { return }
        gravitonArmed = true
        statusText = "Graviton armed — shake phone!"

        if bgTaskId == .invalid {
            bgTaskId = UIApplication.shared.beginBackgroundTask(withName: "TrollmineGraviton") { [weak self] in
                Task { @MainActor in
                    self?.endBgTask()
                }
            }
        }

        guard motionManager.isDeviceMotionAvailable else {
            statusText = "Motion sensor unavailable"
            return
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 20.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion, self.gravitonArmed else { return }
            let now = CACurrentMediaTime()

            let acc = motion.userAcceleration
            let accelMag = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
            if accelMag > 1.35 && (now - self.lastShakeTime) > 0.65 {
                self.lastShakeTime = now
                if !self.gravitonActive {
                    self.triggerGravitonStart(withShake: true)
                } else {
                    self.gravityQueue.async {
                        _ = trollmine_gravity_shake(0.65)
                    }
                }
                return
            }

            if self.gravitonActive && (now - self.lastTiltUpdate) >= 0.08 {
                self.lastTiltUpdate = now
                let g = motion.gravity
                let planar = sqrt(g.x * g.x + g.y * g.y)
                if planar > 0.08 {
                    let angle = atan2(-g.y, g.x)
                    let mag = min(1.8, max(0.35, planar * 1.15))
                    self.gravityQueue.async {
                        _ = trollmine_gravity_update(angle, mag)
                    }
                }
            }
        }
    }

    func triggerGravitonStart(withShake: Bool = false) {
        guard !gravityStarting else { return }
        gravityStarting = true
        statusText = "Starting Graviton..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            if !self.gravityKrwActive {
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    DispatchQueue.main.async {
                        self.gravityStarting = false
                        self.statusText = "Graviton KRW failed"
                    }
                    return
                }
                _ = trollmine_pe_escape_sandbox()
                self.gravityKrwActive = true
            }

            let ok = trollmine_gravity_start(true, true, 1.0, 0.35, 0.12)
            if ok && withShake {
                _ = trollmine_gravity_shake(0.65)
            }
            DispatchQueue.main.async {
                self.gravityStarting = false
                self.gravitonActive = ok
                self.statusText = ok ? "Graviton active — tilt & shake!" : "Graviton failed to start"
            }
        }
    }

    func stopGraviton() {
        motionManager.stopDeviceMotionUpdates()
        gravitonArmed = false
        let wasActive = gravitonActive
        gravitonActive = false
        statusText = "Stopping Graviton..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            if wasActive {
                _ = trollmine_gravity_stop()
            }
            if self.gravityKrwActive {
                trollmine_f2_krw_backend()?.pointee.teardown?()
                self.gravityKrwActive = false
            }
            DispatchQueue.main.async {
                self.endBgTask()
                self.statusText = "Graviton stopped"
            }
        }
    }

    private func endBgTask() {
        if bgTaskId != .invalid {
            UIApplication.shared.endBackgroundTask(bgTaskId)
            bgTaskId = .invalid
        }
    }
}
