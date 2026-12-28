import SwiftUI

private enum TrollmineTheme {
    static let menuTint = Color(red: 12 / 255, green: 37 / 255, blue: 113 / 255).opacity(0.45)
    static let windowTint = Color(red: 4 / 255, green: 12 / 255, blue: 28 / 255).opacity(0.42)
    static let accentBlue = Color(red: 45 / 255, green: 135 / 255, blue: 255 / 255)
    static let cardStroke = Color.white.opacity(0.14)
}

struct ContentView: View {
    @ObservedObject var coordinator: EngineCoordinator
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

                if isExpanded {
                    Spacer(minLength: 18)
                    expandedLogPanel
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
            .animation(.spring(response: 0.5, dampingFraction: 0.86), value: isExpanded)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .sheet(isPresented: $showCredits) {
            creditsSheet
        }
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
            menuRow(icon: "terminal", title: "Лог запуска", showChevron: true) {
                withAnimation { isExpanded = true }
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
                Text(coordinator.isRunning ? "Выполняется..." : "Запустить Trollmine")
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

    private var expandedLogPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 10) {
                    if coordinator.isRunning {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Circle()
                            .fill(coordinator.stage == .failed ? Color.red : TrollmineTheme.accentBlue)
                            .frame(width: 10, height: 10)
                    }
                    Text(coordinator.stage.rawValue)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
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
            .padding(.horizontal, 22)
            .padding(.top, 20)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if coordinator.logs.isEmpty {
                            Text("Готов к запуску...")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white.opacity(0.55))
                        } else {
                            ForEach(Array(coordinator.logs.enumerated()), id: \.offset) { idx, line in
                                let isLatest = idx == coordinator.logs.count - 1
                                Text(line)
                                    .font(.system(size: isLatest ? 15 : 13, weight: isLatest ? .semibold : .regular, design: .monospaced))
                                    .foregroundColor(.white.opacity(isLatest ? 0.96 : 0.65))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(idx)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 28)
                }
                .onChange(of: coordinator.logs.count) { count in
                    if count > 0 {
                        withAnimation {
                            proxy.scrollTo(count - 1, anchor: .bottom)
                        }
                    }
                }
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
        .ignoresSafeArea(edges: .bottom)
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
