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

@MainActor
final class EngineCoordinator: ObservableObject {
    @Published var stage: PipelineStage = .idle
    @Published var isRunning = false
    @Published var isJailbroken = false
    @Published var statusText = "Готов к запуску"
    @Published var logs: [String] = []

    @AppStorage("tweak.fiveIconDock") var tweakFiveIconDock = false
    @AppStorage("tweak.hideLabels") var tweakHideLabels = false
    @AppStorage("tweak.gridSwitcher") var tweakGridSwitcher = false
    @AppStorage("tweak.floatingDock") var tweakFloatingDock = false
    @AppStorage("tweak.debugOverlay") var tweakDebugOverlay = false

    let deviceInfo = DeviceInfo.current()

    private let profileStore = ProfileStore()

    func log(_ message: String) {
        logs.append("[\(stage.rawValue)] \(message)")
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
        statusText = "Подготовка профиля..."

        let tweakCfg = currentTweakConfig()

        Task {
            defer { isRunning = false }

            stage = .profile
            log("Target: \(deviceInfo.machine) / \(deviceInfo.osBuild)")
            let profileOK = await profileStore.prepareProfile(for: deviceInfo) { [weak self] msg in
                self?.log(msg)
            }
            guard profileOK else {
                stage = .failed
                statusText = "Профиль для \(deviceInfo.machine) не найден"
                log("No signed profile for \(deviceInfo.machine) / \(deviceInfo.osBuild)")
                return
            }

            stage = .kernelRW
            statusText = "Инициализация ядра..."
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
                let sbxOK = trollmine_pe_escape_sandbox()
                let vfsOK = trollmine_pe_init_vfs()

                if respringOnly {
                    _ = trollmine_pe_respring()
                    backend.pointee.teardown?()
                    return (true, info, hdrOK, magic, sbxOK, vfsOK, 0, 0, nil)
                }

                let boot = BootstrapManager().stageEnvironment()
                var appliedMask: Int32 = 0
                let sbPid = trollmine_pe_run_springboard_stage(tweakCfg, &appliedMask)

                backend.pointee.teardown?()
                return (true, info, hdrOK, magic, sbxOK, vfsOK, sbPid, appliedMask, boot)
            }.value

            guard runResult.0 else {
                stage = .failed
                let rc = trollmine_krw_last_error()
                statusText = "Ошибка ядра (код \(rc))"
                log("KRW initialization failed (ds_run rc=\(rc))")
                return
            }
            log(String(format: "KRW ready: kbase=0x%llx slide=0x%llx", runResult.1.kernel_base, runResult.1.kernel_slide))
            log(String(format: "Kernel header magic=0x%08x (%@)", runResult.3, runResult.2 ? "OK" : "MISMATCH"))

            stage = .postExploit
            statusText = "Обход песочницы..."
            log("SBX escape: \(runResult.4 ? "OK" : "FAILED")")
            log("VFS init: \(runResult.5 ? "OK" : "FAILED")")

            if respringOnly {
                stage = .ready
                statusText = "SpringBoard перезапущен"
                log("SpringBoard respring triggered")
                return
            }

            log(runResult.6 > 0 ? "SpringBoard RemoteCall getpid=\(runResult.6) (OK)" : "SpringBoard RemoteCall FAILED (code \(runResult.6))")
            if runResult.7 != 0 {
                log(String(format: "Applied SpringBoard tweaks mask=0x%x", runResult.7))
            }

            stage = .bootstrap
            statusText = "Подготовка окружения..."
            if let boot = runResult.8 {
                log(boot.summary)
            }

            stage = .ready
            isJailbroken = true
            statusText = "Готово"
            log("Ready")
        }
    }

    func applyTweaks() {
        guard !isRunning else { return }
        isRunning = true
        statusText = "Применение твиков..."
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
                stage = .ready
                statusText = "Твики применены"
            } else {
                stage = .failed
                statusText = "Не удалось применить твики"
            }
        }
    }

    func installSileo() {
        _ = SileoInstaller.triggerOTAInstall()
    }
}
