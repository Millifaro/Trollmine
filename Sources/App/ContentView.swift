import SwiftUI

private enum TrollmineTheme {
    static let menuTint = Color(red: 12 / 255, green: 37 / 255, blue: 113 / 255).opacity(0.45)
    static let windowTint = Color(red: 4 / 255, green: 12 / 255, blue: 28 / 255).opacity(0.42)
    static let accentBlue = Color(red: 45 / 255, green: 135 / 255, blue: 255 / 255)
    static let cardStroke = Color.white.opacity(0.14)
}

private enum TrollmineTab: String, CaseIterable {
    case home = "Главная"
    case tweaks = "Твики"
}

struct ContentView: View {
    @ObservedObject var coordinator: EngineCoordinator
    @State private var selectedTab: TrollmineTab = .home
    @State private var isExpanded = false
    @State private var showSettings = false
    @State private var showCredits = false

    private var iosVersion: String {
        UIDevice.current.systemVersion
    }

    var body: some View {
        ZStack {
            Color.clear
                .background(
                    Image("Background_Blue")
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 18, opaque: true)
                )
                .overlay(TrollmineTheme.windowTint)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                headerView
                    .padding(.top, isExpanded ? 16 : 44)
                    .padding(.horizontal, 26)

                if coordinator.isJailbroken {
                    tabBar
                        .padding(.top, 16)
                        .padding(.horizontal, 22)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if selectedTab == .tweaks && coordinator.isJailbroken {
                    Spacer(minLength: 18)
                    tweaksTabView
                        .padding(.horizontal, 22)
                        .padding(.bottom, 28)
                        .transition(.opacity)
                } else if isExpanded {
                    Spacer(minLength: 18)
                    dopamineProgressPanel
                        .padding(.horizontal, 22)
                        .padding(.bottom, 28)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    Spacer(minLength: 24)
                    actionMenuCard
                        .padding(.horizontal, 22)
                    Spacer(minLength: 24)
                    mainActionButton
                        .padding(.horizontal, 22)
                        .padding(.bottom, 28)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .animation(.spring(response: 0.45, dampingFraction: 0.86), value: isExpanded)
            .animation(.spring(response: 0.4, dampingFraction: 0.86), value: coordinator.isJailbroken)
            .animation(.easeInOut(duration: 0.2), value: selectedTab)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .sheet(isPresented: $showCredits) {
            creditsSheet
        }
    }

    private var tabBar: some View {
        HStack(spacing: 6) {
            ForEach(TrollmineTab.allCases, id: \.self) { tab in
                Button {
                    selectedTab = tab
                    if tab == .home && !coordinator.isRunning {
                        isExpanded = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab == .home ? "house.fill" : "slider.horizontal.3")
                            .font(.system(size: 13, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(selectedTab == tab ? .white : .white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(selectedTab == tab ? TrollmineTheme.accentBlue.opacity(0.45) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(TrollmineTheme.menuTint)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(TrollmineTheme.cardStroke, lineWidth: 0.75)
        )
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Trollmine")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text("iOS \(iosVersion) (\(coordinator.deviceInfo.osBuild)) • \(coordinator.deviceInfo.machine)")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.82))
            Text("ANE F2 • v0.1.0")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionMenuCard: some View {
        VStack(spacing: 0) {
            menuRow(icon: "gearshape", title: "Настройки", showChevron: true) {
                showSettings = true
            }
            rowDivider
            menuRow(icon: "arrow.clockwise", title: "Перезапустить SpringBoard", showChevron: false) {
                withAnimation { isExpanded = true }
                coordinator.runPipeline(respringOnly: true)
            }
            rowDivider
            menuRow(icon: "arrow.down.app", title: "Установить Sileo", showChevron: false) {
                coordinator.installSileo()
            }
            rowDivider
            menuRow(icon: "info.circle", title: "О проекте", showChevron: true) {
                showCredits = true
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(TrollmineTheme.menuTint)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(TrollmineTheme.cardStroke, lineWidth: 0.75)
        )
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(height: 0.5)
            .padding(.horizontal, 16)
    }

    private func menuRow(icon: String, title: String, showChevron: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer()
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 17)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var mainActionButton: some View {
        Button {
            withAnimation { isExpanded = true }
            coordinator.runPipeline()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 17, weight: .semibold))
                Text(coordinator.isRunning ? "Выполняется..." : (coordinator.isJailbroken ? "Перезапустить Trollmine" : "Запустить Trollmine"))
                    .font(.system(size: 18, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(TrollmineTheme.accentBlue.opacity(0.45))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .disabled(coordinator.isRunning)
    }

    private var dopamineProgressPanel: some View {
        VStack(spacing: 20) {
            HStack {
                Spacer()
                if !coordinator.isRunning {
                    Button {
                        withAnimation { isExpanded = false }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)

            Spacer(minLength: 10)

            VStack(spacing: 16) {
                if coordinator.isRunning {
                    ProgressView()
                        .scaleEffect(1.35)
                        .tint(.white)
                        .frame(width: 44, height: 44)
                } else {
                    Image(systemName: coordinator.stage == .failed ? "xmark.circle.fill" : "checkmark.circle.fill")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundColor(coordinator.stage == .failed ? .red : TrollmineTheme.accentBlue)
                }

                Text(coordinator.statusText)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .animation(.easeInOut(duration: 0.2), value: coordinator.statusText)
            }

            HStack(spacing: 8) {
                stepDot(active: stageIndex >= 1, label: "Профиль")
                stepDot(active: stageIndex >= 2, label: "Ядро")
                stepDot(active: stageIndex >= 3, label: "Система")
                stepDot(active: stageIndex >= 4, label: "Готово")
            }
            .padding(.top, 6)

            Spacer(minLength: 12)

            if coordinator.isJailbroken && !coordinator.isRunning {
                Button {
                    withAnimation { selectedTab = .tweaks }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.3")
                        Text("Открыть твики")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(TrollmineTheme.accentBlue.opacity(0.45))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.22), lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(TrollmineTheme.menuTint)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(TrollmineTheme.cardStroke, lineWidth: 0.75)
        )
    }

    private var stageIndex: Int {
        switch coordinator.stage {
        case .idle: return 0
        case .profile: return 1
        case .kernelRW: return 2
        case .postExploit, .bootstrap: return 3
        case .ready: return 4
        case .failed: return 0
        }
    }

    private func stepDot(active: Bool, label: String) -> some View {
        VStack(spacing: 6) {
            Capsule()
                .fill(active ? TrollmineTheme.accentBlue : Color.white.opacity(0.18))
                .frame(width: 44, height: 5)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(active ? 0.92 : 0.45))
        }
    }

    private var tweaksTabView: some View {
        VStack(spacing: 16) {
            ScrollView {
                VStack(spacing: 0) {
                    tweakToggleRow(icon: "dock.rectangle", title: "5 иконок в доке", isOn: $coordinator.tweakFiveIconDock)
                    rowDivider
                    tweakToggleRow(icon: "textformat", title: "Скрыть подписи иконок", isOn: $coordinator.tweakHideLabels)
                    rowDivider
                    tweakToggleRow(icon: "square.grid.2x2", title: "Сетка App Switcher", isOn: $coordinator.tweakGridSwitcher)
                    rowDivider
                    tweakToggleRow(icon: "rectangle.bottomthird.inset.filled", title: "Плавающий док", isOn: $coordinator.tweakFloatingDock)
                    rowDivider
                    tweakToggleRow(icon: "ladybug", title: "Debug Overlay", isOn: $coordinator.tweakDebugOverlay)
                }
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(TrollmineTheme.menuTint)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(TrollmineTheme.cardStroke, lineWidth: 0.75)
                )
            }

            if !coordinator.statusText.isEmpty {
                Text(coordinator.statusText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.72))
            }

            HStack(spacing: 12) {
                Button {
                    coordinator.applyTweaks()
                } label: {
                    Text(coordinator.isRunning ? "Применение..." : "Применить")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(TrollmineTheme.accentBlue.opacity(0.45))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.22), lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
                .disabled(coordinator.isRunning)

                Button {
                    coordinator.runPipeline(respringOnly: true)
                } label: {
                    Text("Респринг")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(TrollmineTheme.menuTint)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(TrollmineTheme.cardStroke, lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
                .disabled(coordinator.isRunning)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tweakToggleRow(icon: String, title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.white.opacity(0.92))
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
            }
        }
        .tint(TrollmineTheme.accentBlue)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var settingsSheet: some View {
        NavigationStack {
            List {
                Section("Устройство") {
                    LabeledContent("Модель", value: coordinator.deviceInfo.machine)
                    LabeledContent("Сборка", value: coordinator.deviceInfo.osBuild)
                    LabeledContent("iOS", value: iosVersion)
                }
                Section("Твики SpringBoard") {
                    Toggle("5 иконок в доке", isOn: $coordinator.tweakFiveIconDock)
                    Toggle("Скрыть подписи иконок", isOn: $coordinator.tweakHideLabels)
                    Toggle("Сетка App Switcher", isOn: $coordinator.tweakGridSwitcher)
                    Toggle("Плавающий док", isOn: $coordinator.tweakFloatingDock)
                    Toggle("Debug Overlay", isOn: $coordinator.tweakDebugOverlay)
                }
                Section("Движок") {
                    LabeledContent("KRW", value: "ANE F2")
                    LabeledContent("Post-Exploit", value: "SBX / VFS / RemoteCall")
                }
            }
            .navigationTitle("Настройки")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { showSettings = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var creditsSheet: some View {
        NavigationStack {
            List {
                Section("Trollmine") {
                    Text("Semi-jailbreak & tweak loader на базе ANE F2 KRW, SBX escape, VFS overwrite и SpringBoard RemoteCall.")
                        .font(.footnote)
                }
                Section("Версия") {
                    LabeledContent("Приложение", value: "Trollmine 0.1.0")
                    LabeledContent("Архитектура", value: "arm64e")
                }
            }
            .navigationTitle("О проекте")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { showCredits = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
