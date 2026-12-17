import AppKit
import SwiftUI

private final class InputPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class BottomPanels {
    private let state: AppState
    private var voicePanel: NSPanel?
    private var textPanel: NSPanel?

    init(state: AppState) { self.state = state }

    private func panel(size: NSSize, key: Bool) -> NSPanel {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let rect = NSRect(x: frame.midX - size.width / 2, y: frame.minY + 28, width: size.width, height: size.height)
        let p = InputPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .floating
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.ignoresMouseEvents = !key
        return p
    }

    func setListening(_ listening: Bool) {
        if !listening { voicePanel?.orderOut(nil); voicePanel = nil; return }
        guard voicePanel == nil else { return }
        let p = panel(size: NSSize(width: 162, height: 44), key: false)
        p.contentView = NSHostingView(rootView: ListeningPill(state: state))
        p.orderFrontRegardless()
        voicePanel = p
    }

    func openText() {
        if let textPanel, textPanel.isVisible { textPanel.makeKeyAndOrderFront(nil); return }
        let p = panel(size: NSSize(width: 360, height: 50), key: true)
        p.contentView = NSHostingView(rootView: TextPill(state: state, dismiss: { [weak self] in self?.closeText() }))
        textPanel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }

    func closeText() { textPanel?.orderOut(nil); textPanel = nil }
}

private struct ListeningPill: View {
    @ObservedObject var state: AppState
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "mic.fill").foregroundStyle(.primary)
            HStack(spacing: 3) {
                ForEach(0..<11) { i in
                    Capsule().fill(.primary.opacity(0.75))
                        .frame(width: 3, height: 4 + CGFloat(max(0, min(1, state.microphoneLevel))) * CGFloat(8 + (i % 5) * 3))
                }
            }
            Text("Listening").font(.system(size: 11, weight: .medium))
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .controlGlass(in: Capsule())
        .animation(.easeOut(duration: 0.1), value: state.microphoneLevel)
    }
}

private struct TextPill: View {
    @ObservedObject var state: AppState
    var dismiss: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        HStack(spacing: 12) {
            TextField("Ask Freefall…", text: $text)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit(send)
            Button(action: send) { Image(systemName: "arrow.up.circle.fill").font(.system(size: 22)) }
                .buttonStyle(.plain)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .controlGlass(in: RoundedRectangle(cornerRadius: 17), interactive: true)
        .onAppear { focused = true }
        .onExitCommand(perform: dismiss)
    }
    func send() {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        state.ask(text)
        dismiss()
    }
}
