import FreefallClient
import FreefallCore
import SwiftUI

/// Settings with a quiet sidebar and flat, separated detail rows.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "General", voice = "Voice", models = "Models", safety = "Safety", shortcuts = "Shortcuts", privacy = "Privacy"
        var id: String { rawValue }
        var icon: (String, Color) {
            switch self {
            case .general: return ("gearshape", .gray)
            case .voice: return ("mic", P.canopy)
            case .models: return ("cpu", P.sky)
            case .safety: return ("shield", P.hold)
            case .shortcuts: return ("command", .gray)
            case .privacy: return ("lock", P.landed)
            }
        }
    }

    @ObservedObject var state: AppState
    @ViewState var pane: Pane? = .general
    @StateObject var mic = MicrophonePermission()
    @StateObject var appNotes = AppNotesModel()
    @ViewState var noteApp = ""
    @ViewState var noteText = ""
    /// The app whose notes Remove is about to delete (asks first).
    @ViewState var removeNotesApp: String?

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $pane)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        switch pane ?? .general {
                        case .general: general
                        case .models: models
                        case .safety: safety
                        case .privacy: privacy
                        case .shortcuts: shortcuts
                        case .voice: voice
                        }
                    }
                    .toggleStyle(SettingsToggleStyle())
                    .labeledContentStyle(SettingsLabeledContentStyle())
                }
                .frame(maxWidth: 740, alignment: .leading)
                .padding(.horizontal, 54)
                .frame(maxWidth: .infinity)
                .padding(.top, 100)
                .padding(.bottom, 48)
            }
            .background(SettingsAppearance.background)
        }
        .font(.system(size: 14))
        .buttonStyle(OutlinedButton())
        .textFieldStyle(SettingsTextFieldStyle())
        .foregroundStyle(Color(white: 0.94))
        .tint(.blue)
        .preferredColorScheme(.dark)
        .frame(minWidth: 880, idealWidth: 1280, minHeight: 620, idealHeight: 800)
        .overlay(alignment: .topLeading) {
            SettingsWindowControls()
                .frame(width: 60, height: 14)
                .padding(.leading, 18)
                .padding(.top, 18)
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    var general: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSection("Behaviour") {
                SettingsRow(title: "Input mode", detail: state.mode.note) {
                    ModeSegments(mode: $state.mode, driveAllowed: state.driveConsent).frame(width: 310)
                }
                SettingsRow(title: "Speed", detail: "Careful waits for the screen to settle after every step.") {
                    VStack(spacing: 6) {
                        Slider(value: $state.speed, in: 0...1, step: 0.5)
                            .accessibilityLabel("Speed")
                            .accessibilityValue(state.speed < 0.25 ? "Careful" : state.speed < 0.75 ? "Balanced" : "Fast")
                        HStack {
                            Text("Careful")
                            Spacer()
                            Text("Balanced")
                            Spacer()
                            Text("Fast")
                        }
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    }.frame(width: 220)
                }
            }
            SettingsSection("Drawing on screen") {
                SettingsRow(title: "Let Freefall draw on my screen", detail: "Boxes, arrows, numbered steps, notes and written answers. Esc clears them; click one to dismiss it.") {
                    Toggle("Let Freefall draw on my screen", isOn: $state.drawingOn).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: "Let the model see its drawings", detail: "The model can check its drawings in screenshots. Private mode never includes them.") {
                    Toggle("Let the model see its drawings", isOn: $state.drawingsVisible).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: "Pointer speed", detail: "Choose how quickly the companion moves across the screen.") {
                    SettingsSegments(title: "Pointer speed",
                        options: [(value: Theme.Buddy.Speed.slow, title: "Slow"),
                                  (value: .normal, title: "Normal"), (value: .fast, title: "Fast")],
                        selection: $state.cursorSpeed)
                        .frame(width: 230)
                }
            }
            startupSection
        }
    }

    var safetySection: some View {
        SettingsSection("Safety") {
            SettingsRow(title: "Ask before sending, deleting, paying or entering a password",
                        detail: "Everything else runs without asking. Off: Freefall never asks.") {
                Toggle("Ask before risky actions", isOn: $state.confirmRisky).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Countdown", detail: "How long a confirmation waits. If you don't choose Now, Freefall does not do it.") {
                SettingsPickerPopover(title: "Countdown",
                    options: (1...10).map { (value: $0, title: "\($0) s") },
                    selection: $state.countdown)
            }
            SettingsRow(title: "Allow Drive mode", detail: "Drive uses your real mouse and keyboard. Press Esc twice to stop.") {
                Toggle("Allow Drive mode", isOn: $state.driveConsent).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Pointer tolerance", detail: state.pointerTolerance.note + " Used in Drive and Dry-run.") {
                SettingsSegments(title: "Pointer tolerance",
                    options: PointerTolerance.allCases.map { (value: $0, title: $0.title) },
                    selection: $state.pointerTolerance)
                    .frame(width: 260)
            }
        }
    }

    var brainSection: some View {
        SettingsSection("Brain") {
            LabeledContent("Brain") {
                HStack(spacing: 8) {
                    statusDot
                    TextField("", text: $state.brainURL).font(T.mono).frame(width: 230)
                    if case .unreachable = state.status { Button("Retry") { state.connect() } }
                }
            }
            if let note = state.brainNote {
                Text(note).font(T.callout).foregroundStyle(P.ink2).textSelection(.enabled)
            }
            SettingsRow(title: "Start the brain automatically",
                        detail: "When nothing answers at a local brain URL, Freefall starts one with your model and keys.") {
                Toggle("Start the brain automatically", isOn: $state.autoStartBrain).toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Provider") {
                    SettingsPickerPopover(title: "Provider",
                        options: BrainLaunch.providers.map { (value: $0.name, title: $0.name) },
                        selection: Binding(get: { state.provider }, set: { name in
                        state.provider = name
                        state.model = BrainLaunch.provider(named: name).defaultModel
                        state.brainSettingsChanged()
                    }))
            }
            if !state.useChatGPTPlan {
                SettingsRow(title: "Model") {
                    TextField("Model", text: $state.model).font(T.mono).frame(width: 230)
                        .onSubmit { state.brainSettingsChanged() }
                }
            }
            ChatGPTPlanRow(state: state)
        }
    }

    var statusDot: some View {
        let (text, color): (String, Color) = {
            switch state.status {
            case .connected: return ("Connected", P.landed)
            case .connecting: return ("Connecting", P.hold)
            case .unreachable: return ("Not reachable", P.cutaway)
            case .off: return ("Not connected", P.ink3)
            }
        }()
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(T.caption).foregroundStyle(P.ink2)
        }
    }

    @ViewState var keyDraft = KeychainDraft()
    @ViewState var keyAccount = "OPENAI_API_KEY"

    var models: some View {
        VStack(alignment: .leading, spacing: 0) {
            brainSection
            SettingsSection("API keys") {
                SettingsRow(title: "Key") {
                    SettingsPickerPopover(title: "Key",
                        options: BrainLaunch.keyAccounts.map { (value: $0, title: $0) },
                        selection: $keyAccount)
                }
                .onChange(of: keyAccount) { _, _ in
                    keyDraft = KeychainDraft()
                }
                if KeychainStore.has(account: keyAccount) && !keyDraft.replacing {
                    LabeledContent("Saved in Keychain") {
                        Button("Replace") { keyDraft.beginReplacement() }
                    }
                } else {
                    HStack {
                        SecureField("Paste the key", text: $keyDraft.value)
                        Button("Save") {
                            if keyDraft.save(using: { KeychainStore.save($0, account: keyAccount) }) {
                                state.keySaved(account: keyAccount)
                            }
                        }.disabled(!keyDraft.canSave)
                    }
                }
                if keyDraft.saveFailed { Text("Could not save to Keychain. Try again.").foregroundStyle(.red) }
            }
        }
    }

    var safety: some View { VStack(alignment: .leading, spacing: 0) { safetySection } }

    var privacy: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSection("What leaves your Mac") {
                SettingsRow(title: "Share") {
                    SettingsPickerPopover(title: "Share",
                        options: [(value: CaptureMode.screen, title: "Whole screen"),
                                  (value: .app, title: "Private mode: one app")],
                        selection: $state.captureMode)
                }
                if state.captureMode == .app {
                    SettingsRow(title: "App to share") {
                        SettingsPickerPopover(title: "App to share",
                            options: [(value: "", title: "Pick an app")] +
                                Self.appChoices(state.privateApp).map { (value: $0, title: $0) },
                            selection: $state.privateApp)
                    }
                }
            }
            SettingsSection("What the model sees") {
                Toggle("Let the model see Freefall", isOn: $state.letModelSeeFreefall)
            }
            memorySection
            appNotesSection
            SettingsSection("Permissions") {
                permissionRow("Screen Recording", CGPreflightScreenCaptureAccess()) {
                    PermissionsModel.open("Privacy_ScreenCapture")
                }
                permissionRow("Accessibility", AXIsProcessTrusted()) {
                    PermissionsModel.open("Privacy_Accessibility")
                }
                permissionRow("Microphone", mic.status == .authorized,
                              button: mic.status == .notDetermined ? "Allow" : "Open") {
                    Task { await mic.resolve { PermissionsModel.open("Privacy_Microphone") } }
                }
                .disabled(mic.requesting)
                .onAppear { mic.refresh() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    mic.refresh()
                }
            }
        }
    }

    /// Running apps for the Private mode picker, keeping the saved one listed.
    static func appChoices(_ saved: String) -> [String] {
        var apps = AppState.shareableApps()
        if !saved.isEmpty, !apps.contains(saved) { apps.insert(saved, at: 0) }
        return apps
    }

    func permissionRow(_ name: String, _ ok: Bool, button: String = "Open", action: @escaping () -> Void) -> some View {
        LabeledContent(name) {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle").foregroundStyle(ok ? P.landed : P.ink3)
                Button(button, action: action)
            }
        }
    }

    var shortcuts: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSection("Keys") {
                LabeledContent("Talk") {
                    ShortcutRecorder(current: state.companion.talk, others: [state.companion.stop, state.companion.open, state.companion.text],
                                     clearable: false, onSet: { s in
                        if let s { state.companion.talk = s }
                    }, onRecording: shortcutRecording, allowRightModifiers: true)
                }
                LabeledContent("Open the command box") {
                    ShortcutRecorder(current: state.companion.open, others: [state.companion.talk, state.companion.stop, state.companion.text],
                                     clearable: true, onSet: { s in
                        state.companion.open = s
                    }, onRecording: shortcutRecording)
                }
                if let note = state.openShortcutNote { Text(note).font(T.callout).foregroundStyle(P.cutaway) }
                LabeledContent("Text request") {
                    ShortcutRecorder(current: state.companion.text, others: [state.companion.talk, state.companion.stop, state.companion.open],
                                     clearable: true, onSet: { state.companion.text = $0 }, onRecording: shortcutRecording,
                                     allowRightModifiers: true)
                }
                LabeledContent("Stop everything") { Keycap(text: "Esc Esc") }
                LabeledContent("Also stop with") {
                    ShortcutRecorder(current: state.companion.stop, others: [state.companion.talk, state.companion.open, state.companion.text],
                                     clearable: true, onSet: { s in
                        state.companion.stop = s
                    }, onRecording: shortcutRecording)
                }
                LabeledContent("Confirm / cancel") { HStack { Keycap(text: "Return"); Keycap(text: "Esc") } }
                if let note = state.shortcutNote { Text(note).font(T.callout).foregroundStyle(P.cutaway) }
            }
        }
    }

    func shortcutRecording(_ active: Bool) {
        state.recordingShortcut = active
        state.shortcutsChanged?()
    }

    @ViewState var microphoneList: [AudioInputDevice] = []

    var voice: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSection("Voice") {
                SettingsRow(title: "Talk activation",
                    detail: state.companion.talkMode == .hold
                        ? "Hold the talk shortcut to speak; release it to finish."
                        : "Press the talk shortcut to start speaking; press it again to finish.") {
                    SettingsSegments(title: "Talk activation",
                        options: [(value: TalkMode.hold, title: "Hold"), (value: .press, title: "Press")],
                        selection: $state.companion.talkMode).frame(width: 180)
                }
                SettingsRow(title: "Microphone") {
                    SettingsPickerPopover(title: "Microphone",
                        options: [(value: "", title: "System default")] +
                            microphoneList.map { (value: $0.uid, title: $0.name) } +
                            (state.companion.microphoneUID.flatMap { uid in
                                MicrophoneChoice.resolve(uid: uid, in: microphoneList) == nil
                                    ? [(value: uid, title: "Not connected (system default)")] : nil
                            } ?? []),
                        selection: Binding(get: { state.companion.microphoneUID ?? "" },
                                           set: { state.companion.microphoneUID = $0.isEmpty ? nil : $0 }))
                }
                LabeledContent("Format") { Text("24 kHz mono, 40 ms chunks").font(T.mono).foregroundStyle(P.ink2) }
            }
            SettingsSection("Speech to text") {
                SettingsRow(title: "Language", detail: "The language you speak. It is sent to speech to text and the selected model.") {
                    SettingsPickerPopover(title: "Language",
                        options: BrainLaunch.Voice.languages.map { (value: $0.code, title: $0.name) },
                        selection: Binding(get: { state.voiceLanguage }, set: { code in
                            state.voiceLanguage = code
                            state.brainSettingsChanged()
                        }))
                }
            }
            SpeechRecognitionSection(state: state)
            SettingsSection("") {
                Toggle(isOn: $state.voiceOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Speak replies")
                        Text("Off by default. Answers are always written on screen; this reads them out loud too.")
                            .font(T.callout).foregroundStyle(P.ink2)
                    }
                }
                SettingsRow(title: "Voice engine") {
                    SettingsPickerPopover(title: "Voice engine",
                        options: [(value: SpeechSettings.Engine.system, title: "On this Mac"),
                                  (value: .openai, title: "OpenAI (cloud)"),
                                  (value: .elevenlabs, title: "ElevenLabs (cloud)")],
                        selection: $state.voiceEngine)
                }
                .disabled(!state.voiceOn)
                .onChange(of: state.voiceEngine) { _, _ in state.voiceName = "" }
                if state.voiceEngine == .elevenlabs {
                    ElevenLabsVoiceSettings(state: state)
                } else {
                SettingsRow(title: "Voice") {
                    SettingsPickerPopover(title: "Voice",
                        options: [(value: "", title: "Default")] +
                            (state.voiceEngine == .system
                                ? SystemSpeech.voices.map { (value: $0.id, title: $0.name) }
                                : SpeechSettings.cloudVoices.map { (value: $0, title: $0.capitalized) }),
                        selection: $state.voiceName)
                }
                .disabled(!state.voiceOn)
                }
                HStack {
                    Text("Rate").accessibilityHidden(true)
                    Spacer()
                    Text("Slow").font(T.caption).foregroundStyle(P.ink3)
                    Slider(value: $state.voiceRate, in: 0...1).frame(width: 150)
                        .accessibilityLabel("Speech rate")
                    Text("Fast").font(T.caption).foregroundStyle(P.ink3)
                }
                .disabled(!state.voiceOn)
                LabeledContent("Test") {
                    Button("Play a test reply") { state.playTestReply() }
                        .accessibilityHint("Speaks one sample line in the chosen voice. No microphone needed.")
                }
                .disabled(!state.voiceOn)
                if let error = state.testVoiceError {
                    Text(error).font(T.callout).foregroundStyle(P.cutaway)
                }
                if state.voiceEngine != .elevenlabs {
                Text(state.voiceEngine == .system
                     ? "Spoken on this Mac: no key, nothing leaves your computer. The talk keys or Esc stop it at once."
                     : (KeychainStore.has(account: "OPENAI_API_KEY")
                        ? "Each reply's text goes to OpenAI with your OpenAI key and plays as it streams. The talk keys or Esc stop it at once."
                        : "Needs an OpenAI key (Settings > Models). Until then replies are spoken on this Mac."))
                    .font(T.callout).foregroundStyle(P.ink2)
                }
            }
        }
        .onAppear { microphoneList = state.microphones.inputDevices() }
    }

    @ViewState var launchAtLogin = false
    @ViewState var launchNote: String?

    var startupSection: some View {
        SettingsSection("Startup") {
            SettingsRow(title: "Open Freefall at login", detail: "Start Freefall automatically when you sign in.") {
                Toggle("Open Freefall at login", isOn: Binding(get: { launchAtLogin }, set: { on in
                    state.loginItem.set(on)
                    launchAtLogin = state.loginItem.isOn
                    launchNote = state.loginItem.note
                })).toggleStyle(.switch).labelsHidden()
            }
            if let launchNote { Text(launchNote).font(T.callout).foregroundStyle(P.ink2) }
        }
        .onAppear {
            launchAtLogin = state.loginItem.isOn
            launchNote = state.loginItem.note
        }
    }

    @ViewState var memoryContents = MemoryStore.Contents()

    var memorySection: some View {
        SettingsSection("Memory") {
            Toggle(isOn: $state.companion.memoryEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remember my recent tasks and preferences")
                    Text("Kept only on this Mac in ~/.freefall/memory.json (readable by you alone). A short summary goes to the model you picked with each request, so it plans with your context. Nothing else leaves the Mac.")
                        .font(T.callout).foregroundStyle(P.ink2)
                }
            }
            if memoryContents.isEmpty {
                Text("Nothing remembered yet.").font(T.callout).foregroundStyle(P.ink3)
            } else {
                ForEach(memoryContents.preferences) { e in
                    LabeledContent("Preference") { Text(e.text).font(T.callout).lineLimit(2).textSelection(.enabled) }
                }
                ForEach(memoryContents.tasks) { e in
                    LabeledContent("Task") { Text(e.text).font(T.callout).lineLimit(1).truncationMode(.middle).textSelection(.enabled) }
                }
            }
            Button("Clear memory") {
                state.clearMemory()
                memoryContents = state.memory.load()
            }
            .disabled(memoryContents.isEmpty)
        }
        .onAppear { memoryContents = state.memory.load() }
    }

    /// Per-app notes (#143): the brain keeps them and sends an app's notes
    /// only while that app is the one Freefall works in or the one in front.
    var appNotesSection: some View {
        SettingsSection("") {
            if !appNotes.answer.enabled {
                Text("Notes are off in the brain's config (app_notes = false), so none are sent.")
                    .font(T.callout).foregroundStyle(P.ink3)
            }
            ForEach(appNotes.answer.appNames, id: \.self) { app in
                LabeledContent(app) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            // Keyed by position, never by the text: two equal notes
                            // would make SwiftUI log a fault that quotes them.
                            ForEach(Array((appNotes.answer.apps[app] ?? []).enumerated()), id: \.offset) { _, line in
                                Text(line).font(T.callout).lineLimit(2).textSelection(.enabled)
                            }
                        }
                        Button("Remove") { removeNotesApp = app }
                            .disabled(appNotes.working)
                    }
                }
            }
            SettingsRow(title: "App") {
                SettingsPickerPopover(title: "App",
                    options: [(value: "", title: "Choose a running app")] +
                        appNotes.choices.map { (value: $0, title: $0) },
                    selection: $noteApp)
            }
            TextField("Note", text: $noteText, prompt: Text("One line, up to 200 characters"))
            Button {
                appNotes.add(app: noteApp, note: noteText) { ok in if ok { noteText = "" } }
            } label: { Label("Add note", systemImage: "plus") }
            .disabled(appNotes.working || noteApp.isEmpty || noteText.trimmingCharacters(in: .whitespaces).isEmpty)
            if let why = appNotes.error { Text(why).font(T.callout).foregroundStyle(.red) }
        }
        .confirmationDialog(
            "Remove all notes for \(removeNotesApp ?? "this app")?",
            isPresented: Binding(get: { removeNotesApp != nil }, set: { if !$0 { removeNotesApp = nil } }),
            titleVisibility: .visible
        ) {
            Button("Remove all notes", role: .destructive) {
                if let app = removeNotesApp { appNotes.remove(app: app) }
                removeNotesApp = nil
            }
            Button("Cancel", role: .cancel) { removeNotesApp = nil }
        } message: {
            Text("Every note for this app is deleted. This cannot be undone.")
        }
        .onAppear {
            appNotes.refreshChoices()
            appNotes.refresh()
        }
    }

    var about: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSection("") {
                HStack(spacing: 12) {
                    DropMark(size: 36)
                    VStack(alignment: .leading) {
                        Text("Freefall").font(T.title)
                        Text("Version \(Freefall.version). Open source, model-agnostic.").font(T.callout).foregroundStyle(P.ink2)
                    }
                }
            }
        }
    }
}
