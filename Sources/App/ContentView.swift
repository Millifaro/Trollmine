import SwiftUI

private enum TrollmineTheme {
    static let menuTint = Color(red: 12 / 255, green: 37 / 255, blue: 113 / 255).opacity(0.45)
    static let windowTint = Color(red: 4 / 255, green: 12 / 255, blue: 28 / 255).opacity(0.42)
    static let accentBlue = Color(red: 45 / 255, green: 135 / 255, blue: 255 / 255)
    static let cardStroke = Color.white.opacity(0.14)
}

private enum TrollmineTab: String, CaseIterable {
    case home = "Home"
    case tweaks = "Tweaks"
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionMenuCard: some View {
        VStack(spacing: 0) {
            menuRow(icon: "gearshape", title: "Settings", showChevron: true) {
                showSettings = true
            }
            rowDivider
            menuRow(icon: "arrow.clockwise", title: "Restart SpringBoard", showChevron: false) {
                withAnimation { isExpanded = true }
                coordinator.runPipeline(respringOnly: true)
            }
            rowDivider
            menuRow(icon: "info.circle", title: "Credits", showChevron: true) {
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
                Text(coordinator.isRunning ? "Jailbreaking..." : (coordinator.isJailbroken ? "Jailbroken" : "Jailbreak"))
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
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                HStack(spacing: 8) {
                    Image(systemName: coordinator.stage == .failed ? "xmark" : "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                    Text(coordinator.isRunning ? "Jailbreaking" : (coordinator.stage == .failed ? "Failed" : "Done"))
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                }
                HStack {
                    Spacer()
                    if !coordinator.isRunning {
                        Button {
                            withAnimation { isExpanded = false }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)

            Spacer(minLength: 16)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(coordinator.steps) { step in
                    HStack(spacing: 14) {
                        Group {
                            switch step.state {
                            case .active:
                                ProgressView()
                                    .scaleEffect(0.85)
                                    .tint(.white)
                            case .done:
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.62))
                            case .failed:
                                Image(systemName: "xmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.red)
                            }
                        }
                        .frame(width: 22, height: 22)

                        Text(step.title)
                            .font(.system(size: step.state == .active ? 16 : 15, weight: step.state == .active ? .semibold : .regular))
                            .foregroundColor(step.state == .failed ? .red : .white.opacity(step.state == .active ? 0.98 : 0.62))
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, coordinator.isJailbroken && !coordinator.isRunning ? 16 : 26)
            .animation(.easeInOut(duration: 0.2), value: coordinator.steps)

            if coordinator.isJailbroken && !coordinator.isRunning {
                Button {
                    withAnimation { selectedTab = .tweaks }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.3")
                        Text("Open Tweaks")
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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

    private var tweaksTabView: some View {
        VStack(spacing: 14) {
            ScrollView {
                VStack(spacing: 0) {
                    tweakToggleRow(
                        icon: "iphone.radiowaves.left.and.right",
                        title: "Graviton",
                        isOn: Binding(
                            get: { coordinator.gravitonArmed },
                            set: { coordinator.setGravitonArmed($0) }
                        )
                    )
                    rowDivider
                    HStack(spacing: 14) {
                        Image(systemName: "paintbrush.fill")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(.white.opacity(0.92))
                            .frame(width: 24)
                        Text("Tinted Icons")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)
                        Spacer()
                        ColorPicker("", selection: Binding(
                            get: {
                                Color(red: coordinator.tweakIconTintR, green: coordinator.tweakIconTintG, blue: coordinator.tweakIconTintB)
                            },
                            set: { newColor in
                                let ui = UIColor(newColor)
                                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                                if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
                                    coordinator.tweakIconTintR = Double(r)
                                    coordinator.tweakIconTintG = Double(g)
                                    coordinator.tweakIconTintB = Double(b)
                                }
                            }
                        ), supportsOpacity: false)
                        .labelsHidden()
                        Toggle("", isOn: Binding(
                            get: { coordinator.tweakIconTintEnabled },
                            set: { val in
                                coordinator.tweakIconTintEnabled = val
                                coordinator.applyIconTint()
                            }
                        ))
                        .labelsHidden()
                        .tint(TrollmineTheme.accentBlue)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    rowDivider
                    HStack(spacing: 14) {
                        Image(systemName: "cube.transparent")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(.white.opacity(0.92))
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Cylinder")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.white)
                            Picker("", selection: $coordinator.tweakCylinderStyle) {
                                Text("Cube (Out)").tag(0)
                                Text("Cube (In)").tag(1)
                                Text("Fade").tag(2)
                                Text("Spin").tag(3)
                                Text("Flip").tag(4)
                            }
                            .pickerStyle(.menu)
                            .tint(.white.opacity(0.75))
                            .labelsHidden()
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { coordinator.cylinderActive },
                            set: { coordinator.setCylinderActive($0) }
                        ))
                        .labelsHidden()
                        .tint(TrollmineTheme.accentBlue)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    rowDivider
                    tweakToggleRow(icon: "dock.rectangle", title: "5 Icon Dock", isOn: $coordinator.tweakFiveIconDock)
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

            Text(coordinator.needsRespringToDisable ? "Respring required to disable active tweaks" : coordinator.statusText)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(coordinator.needsRespringToDisable ? Color.yellow.opacity(0.88) : .white.opacity(0.72))

            HStack(spacing: 12) {
                Button {
                    coordinator.applyTweaks()
                } label: {
                    Text(coordinator.isRunning ? "Applying..." : "Apply")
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
                    Text("Respring")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(coordinator.needsRespringToDisable ? TrollmineTheme.accentBlue.opacity(0.35) : TrollmineTheme.menuTint)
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
                Section("Device") {
                    LabeledContent("Model", value: coordinator.deviceInfo.machine)
                    LabeledContent("Build", value: coordinator.deviceInfo.osBuild)
                    LabeledContent("iOS", value: iosVersion)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showSettings = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var creditsSheet: some View {
        NavigationStack {
            List {
                Section("Developers") {
                    LabeledContent("Creator", value: "Millifaro")
                    LabeledContent("Assistant", value: "Gemini")
                }
                Section("Trollmine") {
                    Text("Semi-jailbreak & tweak loader powered by ANE F2 KRW, SBX escape, VFS overwrite and SpringBoard RemoteCall.")
                        .font(.footnote)
                }
                Section("Version") {
                    LabeledContent("App", value: "Trollmine")
                    LabeledContent("Arch", value: "arm64e")
                }
            }
            .navigationTitle("Credits")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showCredits = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
