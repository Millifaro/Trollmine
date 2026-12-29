import Foundation
import SwiftUI
import UIKit
import CoreMotion
import AVFoundation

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
    @Published var cylinderActive = false

    @AppStorage("tweak.fiveIconDock") var tweakFiveIconDock = false
    @AppStorage("tweak.iconTintEnabled") var tweakIconTintEnabled = false
    @AppStorage("tweak.iconTintR") var tweakIconTintR = 0.18
    @AppStorage("tweak.iconTintG") var tweakIconTintG = 0.53
    @AppStorage("tweak.iconTintB") var tweakIconTintB = 1.0
    @AppStorage("tweak.cylinderStyle") var tweakCylinderStyle: Int = 0

    let deviceInfo = DeviceInfo.current()

    private let profileStore = ProfileStore()
    private let motionManager = CMMotionManager()
    private let motionQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "trollmine.motion"
        q.maxConcurrentOperationCount = 1
        return q
    }()
    private let gravityQueue = DispatchQueue(label: "trollmine.gravity", qos: .userInitiated)
    private var silentEngine: AVAudioEngine?
    private var gravityKrwActive = false
    private var gravityStarting = false
    private var tiltInFlight = false
    private var lastSpikeTime: TimeInterval = 0
    private var lastShakeTime: TimeInterval = 0
    private var gravitonStartedAt: TimeInterval = 0
    private var lastTiltUpdate: TimeInterval = 0
    private var cylinderTimer: Timer?
    private var cylinderInFlight = false
    private var bgTaskId: UIBackgroundTaskIdentifier = .invalid

    var desiredMask: Int32 {
        var m: Int32 = 0
        if tweakFiveIconDock { m |= (1 << 0) }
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
            five_icon_dock: tweakFiveIconDock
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
        let tintEnabled = tweakIconTintEnabled
        let tintR = tweakIconTintR
        let tintG = tweakIconTintG
        let tintB = tweakIconTintB

        // Always serialize all KRW/RemoteCall work onto gravityQueue to avoid double-init/teardown panics.
        gravityQueue.async { [weak self] in
            guard let self else { return }
            var didInitHere = false
            if !self.gravityKrwActive {
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    DispatchQueue.main.async {
                        self.isRunning = false
                        self.stage = .failed
                        self.statusText = "Failed to apply tweaks"
                    }
                    return
                }
                _ = trollmine_pe_escape_sandbox()
                self.gravityKrwActive = true
                didInitHere = true
            }

            var applied: Int32 = 0
            _ = trollmine_pe_run_springboard_stage(tweakCfg, &applied)
            if tintEnabled {
                _ = trollmine_apply_icon_tint(true, tintR, tintG, tintB)
            }

            if didInitHere && !self.gravitonActive && !self.cylinderActive {
                trollmine_f2_krw_backend()?.pointee.teardown?()
                self.gravityKrwActive = false
            }

            DispatchQueue.main.async {
                self.isRunning = false
                self.appliedMask |= applied
                self.stage = .ready
                self.statusText = self.needsRespringToDisable ? "Respring required to disable" : "Tweaks applied"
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
        statusText = "Graviton enabled"

        startSilentBackgroundAudio()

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
        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
        motionManager.startDeviceMotionUpdates(to: motionQueue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let now = CACurrentMediaTime()

            let acc = motion.userAcceleration
            let accelMag = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
            // Double-spike shake detection: picking up the phone won't trigger, real shake catches fast.
            // Exact 1.0s cooldown after drop shake before returning icons.
            if accelMag > 1.45 && (now - self.lastShakeTime) > 1.0 {
                if self.lastSpikeTime > 0 && (now - self.lastSpikeTime) < 0.65 {
                    self.lastSpikeTime = 0
                    self.lastShakeTime = now
                    Task { @MainActor in
                        guard self.gravitonArmed, !self.gravityStarting, !self.isRunning else { return }
                        if !self.gravitonActive {
                            self.triggerGravitonStart(withShake: true)
                        } else if (CACurrentMediaTime() - self.gravitonStartedAt) >= 1.0 {
                            self.triggerGravitonResetOnly()
                        }
                    }
                    return
                } else {
                    self.lastSpikeTime = now
                }
            }

            // Never backlog tilt updates on gravityQueue (keeps reset shake instant!).
            if !self.tiltInFlight && (now - self.lastTiltUpdate) >= 0.08 {
                let g = motion.gravity
                let planar = sqrt(g.x * g.x + g.y * g.y)
                if planar > 0.08 {
                    self.lastTiltUpdate = now
                    let angle = atan2(-g.y, g.x)
                    let mag = min(1.8, max(0.35, planar * 1.15))
                    self.tiltInFlight = true
                    Task { @MainActor in
                        guard self.gravitonArmed, self.gravitonActive, !self.gravityStarting else {
                            self.tiltInFlight = false
                            return
                        }
                        self.gravityQueue.async {
                            if self.gravityKrwActive {
                                _ = trollmine_gravity_update(angle, mag)
                            }
                            self.tiltInFlight = false
                        }
                    }
                }
            }
        }
    }

    func triggerGravitonStart(withShake: Bool = false) {
        guard !gravityStarting, !isRunning else { return }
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

            // include_dock = false so Dock icons stay in place
            let ok = trollmine_gravity_start(false, true, 1.0, 0.42, 0.12)
            if ok && withShake {
                _ = trollmine_gravity_shake(0.45)
            }
            DispatchQueue.main.async {
                self.gravityStarting = false
                self.gravitonActive = ok
                if ok {
                    self.gravitonStartedAt = CACurrentMediaTime()
                }
                self.statusText = ok ? "Graviton active" : "Graviton failed to start"
            }
        }
    }

    private func triggerGravitonResetOnly() {
        guard !gravityStarting, !isRunning else { return }
        gravityStarting = true
        statusText = "Resetting icons..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            _ = trollmine_gravity_stop()
            DispatchQueue.main.async {
                self.gravityStarting = false
                self.gravitonActive = false
                self.statusText = "Graviton enabled"
            }
        }
    }

    func stopGraviton() {
        motionManager.stopDeviceMotionUpdates()
        if !cylinderActive {
            stopSilentBackgroundAudio()
        }
        gravitonArmed = false
        let wasActive = gravitonActive
        gravitonActive = false
        isRunning = true
        statusText = "Stopping Graviton..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            if wasActive || self.gravityKrwActive {
                _ = trollmine_gravity_stop()
            }
            if self.gravityKrwActive && !self.cylinderActive {
                trollmine_f2_krw_backend()?.pointee.teardown?()
                self.gravityKrwActive = false
            }
            DispatchQueue.main.async {
                self.isRunning = false
                self.statusText = "Graviton stopped"
                if !self.cylinderActive {
                    self.endBgTask()
                }
            }
        }
    }

    func setCylinderActive(_ active: Bool) {
        if active {
            startCylinder()
        } else {
            stopCylinder()
        }
    }

    private func startCylinder() {
        guard !cylinderActive else { return }
        cylinderActive = true
        statusText = "Cylinder enabled"
        startSilentBackgroundAudio()
        if bgTaskId == .invalid {
            bgTaskId = UIApplication.shared.beginBackgroundTask(withName: "TrollmineCylinder") { [weak self] in
                Task { @MainActor in
                    self?.endBgTask()
                }
            }
        }

        cylinderTimer?.invalidate()
        cylinderTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.cylinderActive, !self.cylinderInFlight, !self.isRunning else { return }
                let style = Int32(self.tweakCylinderStyle)
                self.cylinderInFlight = true
                self.gravityQueue.async {
                    if !self.gravityKrwActive {
                        var info = sm_krw_info_t()
                        guard let backend = trollmine_f2_krw_backend(),
                              let initFn = backend.pointee.initialize,
                              initFn(&info) else {
                            self.cylinderInFlight = false
                            return
                        }
                        _ = trollmine_pe_escape_sandbox()
                        self.gravityKrwActive = true
                    }
                    _ = trollmine_cylinder_tick(style)
                    self.cylinderInFlight = false
                }
            }
        }
    }

    func stopCylinder() {
        cylinderTimer?.invalidate()
        cylinderTimer = nil
        cylinderActive = false
        if !gravitonArmed {
            stopSilentBackgroundAudio()
        }
        statusText = "Stopping Cylinder..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            if self.gravityKrwActive {
                _ = trollmine_cylinder_reset()
                if !self.gravitonActive {
                    trollmine_f2_krw_backend()?.pointee.teardown?()
                    self.gravityKrwActive = false
                }
            }
            DispatchQueue.main.async {
                self.statusText = "Cylinder stopped"
                if !self.gravitonArmed {
                    self.endBgTask()
                }
            }
        }
    }

    private func startSilentBackgroundAudio() {
        guard silentEngine == nil else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            engine.attach(player)
            let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0
            let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4410)!
            buf.frameLength = 4410
            try engine.start()
            player.scheduleBuffer(buf, at: nil, options: .loops)
            player.play()
            silentEngine = engine
        } catch {
            // Fall back to standard background task window if audio session fails
        }
    }

    private func stopSilentBackgroundAudio() {
        silentEngine?.stop()
        silentEngine = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func applyIconTint() {
        guard !isRunning else { return }
        isRunning = true
        let enabled = tweakIconTintEnabled
        let r = tweakIconTintR
        let g = tweakIconTintG
        let b = tweakIconTintB
        statusText = enabled ? "Applying icon tint..." : "Clearing icon tint..."

        gravityQueue.async { [weak self] in
            guard let self else { return }
            var didInitHere = false
            if !self.gravityKrwActive {
                var info = sm_krw_info_t()
                guard let backend = trollmine_f2_krw_backend(),
                      let initFn = backend.pointee.initialize,
                      initFn(&info) else {
                    DispatchQueue.main.async {
                        self.isRunning = false
                        self.statusText = "Icon tint KRW failed"
                    }
                    return
                }
                _ = trollmine_pe_escape_sandbox()
                self.gravityKrwActive = true
                didInitHere = true
            }

            let ok = trollmine_apply_icon_tint(enabled, r, g, b)

            if didInitHere && !self.gravitonActive && !self.cylinderActive {
                trollmine_f2_krw_backend()?.pointee.teardown?()
                self.gravityKrwActive = false
            }

            DispatchQueue.main.async {
                self.isRunning = false
                self.statusText = ok ? (enabled ? "Icon tint applied" : "Icon tint cleared") : "Icon tint not supported"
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
