import Foundation
import FreefallClient
import SwiftUI

private struct CodexModel: Decodable, Identifiable {
    let id: String
    let name: String
    let efforts: [String]
}

private final class CodexModels: ObservableObject {
    @Published var models: [CodexModel] = []
    @Published var loading = false
    @Published var error: String?

    func refresh() {
        guard !loading else { return }
        loading = true
        error = nil
        DispatchQueue.global(qos: .utility).async {
            var found: [CodexModel]?
            if let cmd = try? BrainProcess.tool(["chatgpt-models"]) {
                let p = Process(), out = Pipe()
                p.executableURL = URL(fileURLWithPath: cmd.executable)
                p.arguments = cmd.arguments
                p.standardOutput = out
                p.standardError = FileHandle.nullDevice
                p.standardInput = FileHandle.nullDevice
                if (try? p.run()) != nil {
                    let data = out.fileHandleForReading.readDataToEndOfFile()
                    p.waitUntilExit()
                    if p.terminationStatus == 0 { found = try? JSONDecoder().decode([CodexModel].self, from: data) }
                }
            }
            let result = found
            DispatchQueue.main.async {
                self.models = result ?? []
                self.error = result == nil ? "Could not load models from Codex. Check your ChatGPT sign-in and try again." : nil
                self.loading = false
            }
        }
    }
}

struct ChatGPTModelPicker: View {
    @ObservedObject var state: AppState
    @StateObject private var catalog = CodexModels()

    private var efforts: [String] {
        catalog.models.first(where: { $0.id == state.model })?.efforts ?? ["low", "medium", "high", "xhigh"]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SettingsRow(title: "Model") {
                Button("Refresh") { catalog.refresh() }
                    .buttonStyle(OutlinedButton()).disabled(catalog.loading)
                if catalog.loading { ProgressView().controlSize(.small) }
                SettingsPickerPopover(title: "Model",
                    options: [(value: "default", title: "Codex default")] +
                        ((state.model != "default" && !catalog.models.contains(where: { $0.id == state.model }))
                            ? [(value: state.model, title: state.model)] : []) +
                        catalog.models.map { (value: $0.id, title: $0.name) },
                    selection: Binding(get: { state.model }, set: { value in
                state.model = value
                let available = catalog.models.first(where: { $0.id == value })?.efforts ?? []
                if !available.isEmpty && !available.contains(state.chatgptEffort) { state.chatgptEffort = available[0] }
                state.brainSettingsChanged()
            }))
            }
            SettingsRow(title: "Reasoning") {
                SettingsPickerPopover(title: "Reasoning",
                    options: (efforts.contains(state.chatgptEffort) ? efforts : [state.chatgptEffort] + efforts)
                        .map { (value: $0, title: $0.capitalized) },
                    selection: Binding(get: { state.chatgptEffort }, set: {
                state.chatgptEffort = $0
                state.brainSettingsChanged()
            }))
            }
            if let error = catalog.error { Text(error).font(T.callout).foregroundStyle(P.cutaway) }
        }
        .onAppear { catalog.refresh() }
    }
}
