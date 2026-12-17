import Foundation
import FreefallClient
import FreefallCore
import SwiftUI

private final class NoVoiceRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct ElevenLabsVoiceSettings: View {
    @ObservedObject var state: AppState
    @State private var key = KeychainDraft()
    @State private var voices: [Voice] = []
    @State private var error: String?
    @State private var loading = false

    struct Voice: Decodable, Identifiable {
        let voice_id: String
        let name: String
        var id: String { voice_id }
    }
    struct Response: Decodable { let voices: [Voice] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if KeychainStore.has(account: "ELEVENLABS_API_KEY") && !key.replacing {
                LabeledContent("ElevenLabs key saved in Keychain") {
                    Button("Replace") { key.beginReplacement() }
                }
            } else {
                HStack {
                    SecureField("ElevenLabs API key", text: $key.value)
                        .textFieldStyle(SettingsTextFieldStyle())
                    Button("Save") {
                        if key.save(using: { KeychainStore.save($0, account: "ELEVENLABS_API_KEY") }) {
                            state.speechChanged()
                            loadVoices()
                        }
                    }.disabled(!key.canSave)
                }
                if key.saveFailed { Text("Could not save to Keychain.").foregroundStyle(.red) }
            }
            SettingsRow(title: "Voice") {
                Button("Refresh") { loadVoices() }.disabled(loading)
                if loading { ProgressView().controlSize(.small) }
                SettingsPickerPopover(title: "Voice",
                    options: [(value: "", title: "Choose a voice")] +
                        ((!state.voiceName.isEmpty && !voices.contains(where: { $0.id == state.voiceName }))
                            ? [(value: state.voiceName, title: "Saved voice")] : []) +
                        voices.map { (value: $0.id, title: $0.name) },
                    selection: $state.voiceName)
            }
            if let error { Text(error).font(T.callout).foregroundStyle(.red) }
        }
        .onAppear { loadVoices() }
    }

    func loadVoices() {
        guard !loading, let apiKey = KeychainStore.read(account: "ELEVENLABS_API_KEY"), !apiKey.isEmpty else { return }
        loading = true
        error = nil
        var request = URLRequest(url: URL(string: "https://api.elevenlabs.io/v1/voices")!)
        request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        request.timeoutInterval = 20
        let session = URLSession(configuration: .ephemeral, delegate: NoVoiceRedirects(), delegateQueue: nil)
        session.dataTask(with: request) { data, response, _ in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let result = data.flatMap { try? JSONDecoder().decode(Response.self, from: $0) }
            DispatchQueue.main.async {
                loading = false
                if (200..<300).contains(status), let result {
                    voices = result.voices.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                } else {
                    error = status == 0 ? "Could not load voices. Check your connection." : "Could not load voices (HTTP \(status)). Check the key and its permissions."
                }
            }
            session.finishTasksAndInvalidate()
        }.resume()
    }
}
