import AppKit
import FreefallCore

/// Modifier-only hotkeys cannot be registered with Carbon. The per-device
/// flag bits distinguish the right keys from their left-hand counterparts.
final class RightModifierMonitor {
    private var local: Any?
    private var global: Any?
    private var pending: DispatchWorkItem?
    private var singleActive = false
    private var pairActive = false
    private var optionDown = false
    private let talk: Shortcut
    private let text: Shortcut?
    private let talkDown: () -> Void
    private let talkUp: () -> Void
    private let openText: () -> Void

    init(talk: Shortcut, text: Shortcut?, talkDown: @escaping () -> Void,
         talkUp: @escaping () -> Void, openText: @escaping () -> Void) {
        self.talk = talk
        self.text = text
        self.talkDown = talkDown
        self.talkUp = talkUp
        self.openText = openText
        local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handle(event)
            return event
        }
        global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            DispatchQueue.main.async { self?.handle(event) }
        }
    }

    private func fire(_ shortcut: Shortcut) {
        if talk == shortcut { talkDown() }
        if text == shortcut { openText() }
    }

    private func release(_ shortcut: Shortcut) {
        if talk == shortcut { talkUp() }
    }

    private func handle(_ event: NSEvent) {
        let flags = event.modifierFlags.rawValue
        let option = flags & 0x40 != 0
        let command = flags & 0x10 != 0
        let pair = option && command
        if pair && !pairActive {
            pending?.cancel()
            pending = nil
            if singleActive { release(.rightOption); singleActive = false }
            pairActive = true
            fire(.defaultText)
        } else if !pair && pairActive {
            pairActive = false
            release(.defaultText)
        }
        if option && !optionDown && !pair {
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.optionDown, !self.pairActive else { return }
                self.singleActive = true
                self.fire(.rightOption)
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
        }
        if !option && optionDown {
            let shortTap = pending != nil && !pairActive
            pending?.cancel()
            pending = nil
            if singleActive { release(.rightOption); singleActive = false }
            else if shortTap { fire(.rightOption); release(.rightOption) }
        }
        optionDown = option
    }

    deinit {
        pending?.cancel()
        if singleActive { release(.rightOption) }
        if pairActive { release(.defaultText) }
        if let local { NSEvent.removeMonitor(local) }
        if let global { NSEvent.removeMonitor(global) }
    }
}
