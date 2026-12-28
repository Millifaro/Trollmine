import SwiftUI

struct ContentView: View {
    @ObservedObject var coordinator: EngineCoordinator

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Device: \(coordinator.deviceInfo.machine)")
                        .font(.subheadline.monospaced())
                    Text("Build: \(coordinator.deviceInfo.osBuild)")
                        .font(.subheadline.monospaced())
                    Text("Stage: \(coordinator.stage.rawValue)")
                        .font(.subheadline.bold())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)

                Button(action: { coordinator.runPipeline() }) {
                    Text(coordinator.isRunning ? "Running..." : "Bootstrap")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .disabled(coordinator.isRunning)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(coordinator.logs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.caption.monospaced())
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(10)
                }
                .background(Color(.systemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(.separator), lineWidth: 1)
                )
            }
            .padding()
            .navigationTitle("Trollmine")
        }
    }
}
