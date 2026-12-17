import AppKit
import FreefallCore
import SwiftUI

/// Shows a shortcut and records a new one: press Change, then the keys.
/// Esc cancels. A shortcut macOS already uses is refused with the reason;
/// a soft conflict (input source switching) is kept with a warning.
struct ShortcutRecorder: View {
    var current: Shortcut?
    /// The other Freefall shortcuts: a new one must differ from each.
    var others: [Shortcut?]
    var clearable: Bool
    var onSet: (Shortcut?) -> Void
    var onRecording: (Bool) -> Void = { _ in }
    var allowRightModifiers = false

    @ViewState private var recording = false
    @ViewState private var monitor: Any?
    @ViewState private var problem: ShortcutRules.Conflict?
    @ViewState private var modifierCandidate: Shortcut?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Keycap(text: recording ? "Press keys" : current?.display ?? "None")
                Button(recording ? "Cancel" : "Change") { recording ? stop() : start() }
                if clearable, current != nil, !recording {
                    Button("Remove") {
                        problem = nil
                        onSet(nil)
                    }
                }
            }
            if let p = problem ?? current.flatMap({ ShortcutRules.conflict($0, others: others.compactMap { $0 }) }) {
                Text(p.message).font(T.caption).foregroundStyle(p.blocking ? P.cutaway : P.hold)
                    .multilineTextAlignment(.trailing).frame(maxWidth: 280, alignment: .trailing)
            }
        }
        .onDisappear { stop() }
    }

    func start() {
        problem = nil
        modifierCandidate = nil
        recording = true
        onRecording(true)
        NSApp.activate(ignoringOtherApps: true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { e in
            if e.type == .flagsChanged {
                guard allowRightModifiers else { return e }
                let raw = e.modifierFlags.rawValue
                let rightOption = raw & 0x40 != 0
                let rightCommand = raw & 0x10 != 0
                if rightOption && rightCommand { modifierCandidate = .defaultText }
                else if rightOption && modifierCandidate == nil { modifierCandidate = .rightOption }
                else if !rightOption, let candidate = modifierCandidate {
                    let c = ShortcutRules.conflict(candidate, others: others.compactMap { $0 })
                    problem = c
                    if !(c?.blocking ?? false) { onSet(candidate) }
                    stop()
                }
                return e
            }
            let s = Shortcut(keyCode: e.keyCode, modifiers: Shortcut.modifiers(fromFlags: UInt64(e.modifierFlags.rawValue)))
            if s.keyCode == Shortcut.escapeKeyCode && s.modifiers.isEmpty {
                stop()
                return nil
            }
            let c = ShortcutRules.conflict(s, others: others.compactMap { $0 })
            problem = c
            if !(c?.blocking ?? false) { onSet(s) }
            stop()
            return nil  // the recorded keys go nowhere else
        }
    }

    func stop() {
        guard recording else { return }
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        onRecording(false)
    }
}
