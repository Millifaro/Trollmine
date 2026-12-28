import SwiftUI

private enum TrollmineTheme {
    static let menuTint = Color(red: 12 / 255, green: 37 / 255, blue: 113 / 255).opacity(0.42)
    static let windowTint = Color(red: 4 / 255, green: 5 / 255, blue: 10 / 255).opacity(0.58)
    static let accentBlue = Color(red: 58 / 255, green: 130 / 255, blue: 246 / 255)
    static let cardStroke = Color.white.opacity(0.12)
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
            Image("Background_Blue")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
                .blur(radius: 28, opaque: true)
                .overlay(TrollmineTheme.windowTint.ignoresSafeArea())

            VStack(spacing: 0) {
                headerView
                    .padding(.top, isExpanded ? 24 : 52)
                    .padding(.horizontal, 26)

                Spacer(minLength: 20)

                if isExpanded {
                    expandedLogPanel
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    VStack(spacing: 14) {
                        actionMenuCard
                        mainActionButton
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 34)
                    .transition(.opacity)
                }
            }
            .animation(.spring(response: 0.55, dampingFraction: 0.86), value: isExpanded)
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("Trollmine")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            Text("iOS \(iosVersion) (\(coordinator.deviceInfo.osBuild)) • \(coordinator.deviceInfo.machine)")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
            Text("v0.1.0 • ANE F2 Engine")
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionMenuCard: some View {
        VStack(spacing: 0) {
            menuRow(icon: "gearshape.fill", title: "Settings") {
                showSettings = true
            }
            Divider().background(Color.white.opacity(0.12))
            menuRow(icon: "terminal.fill", title: "View Last Log") {
                withAnimation {
                    isExpanded = true
                }
            }
            Divider().background(Color.white.opacity(0.12))
            menuRow(icon: "info.circle.fill", title: "About Trollmine") {
                showCredits = true
            }
        }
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

    private func menuRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(TrollmineTheme.accentBlue)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.45))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var mainActionButton: some View {
        Button {
            withAnimation {
                isExpanded = true
            }
            coordinator.runPipeline()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 17, weight: .semibold))
                Text(coordinator.isRunning ? "Running..." : "Start Trollmine")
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
                        withAnimation {
                            isExpanded = false
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if coordinator.logs.isEmpty {
                            Text("Ready to initialize...")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white.opacity(0.5))
                        } else {
                            ForEach(Array(coordinator.logs.enumerated()), id: \.offset) { idx, line in
                                let isLatest = idx == coordinator.logs.count - 1
                                Text(line)
                                    .font(.system(size: isLatest ? 16 : 14, weight: isLatest ? .semibold : .regular, design: .monospaced))
                                    .foregroundColor(.white.opacity(isLatest ? 0.96 : 0.62))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id(idx)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 24)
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
                Section("Target") {
                    LabeledContent("Machine", value: coordinator.deviceInfo.machine)
                    LabeledContent("Build", value: coordinator.deviceInfo.osBuild)
                    LabeledContent("iOS", value: iosVersion)
                }
                Section("Engine") {
                    LabeledContent("KRW Backend", value: "ANE F2")
                    LabeledContent("Post-Exploit", value: "SBX / VFS / RemoteCall")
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
                Section("Trollmine") {
                    Text("Semi-jailbreak & tweak loader built on ANE F2 KRW, SBX escape, VFS overwrite and SpringBoard RemoteCall.")
                        .font(.footnote)
                }
                Section("Version") {
                    LabeledContent("App", value: "Trollmine 0.1.0")
                    LabeledContent("Architecture", value: "arm64e")
                }
            }
            .navigationTitle("About Trollmine")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showCredits = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
