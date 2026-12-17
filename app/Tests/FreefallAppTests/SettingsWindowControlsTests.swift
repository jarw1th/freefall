import AppKit
import SwiftUI
import Testing
@testable import FreefallApp

@MainActor
@Test func settingsTrafficLightsKeepNativeButtonsActionsAndReferenceSpacing() throws {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 880, height: 620),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
    defer { window.orderOut(nil) }
    let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    let original = try kinds.map { try #require(window.standardWindowButton($0)) }
    let actions = original.map(\.action)
    let host = SettingsWindowControls.ControlsHost(frame: NSRect(x: 16, y: 18, width: 60, height: 14))
    window.contentView?.addSubview(host)
    host.layoutSubtreeIfNeeded()

    for (index, button) in original.enumerated() {
        #expect(window.standardWindowButton(kinds[index]) === button)
        #expect(button.action == actions[index])
        #expect(button.frame.size == NSSize(width: 14, height: 14))
        #expect(button.frame.minX == CGFloat(index) * 23)
        #expect(button.frame.minY == 0)
        #expect(button.isDescendant(of: host))
    }
}

@MainActor
@Test func settingsTrafficLightsHaveEqualWindowEdgeInsets() async throws {
    _ = NSApplication.shared
    let suite = "ai.freefall.settings-window-inset-tests"
    let store = try #require(UserDefaults(suiteName: suite))
    store.removePersistentDomain(forName: suite)
    defer { store.removePersistentDomain(forName: suite) }
    let window = AppWindows.make("settings", state: AppState(store: store))
    defer { window.orderOut(nil) }
    let content = try #require(window.contentView)
    for _ in 0..<5 {
        content.layoutSubtreeIfNeeded()
        await Task.yield()
    }
    let close = try #require(window.standardWindowButton(.closeButton))
    let rect = content.convert(close.bounds, from: close)
    let top = content.isFlipped ? rect.minY : content.bounds.height - rect.maxY
    #expect(abs(rect.minX - 18) < 1)
    #expect(abs(top - 18) < 1)

    window.setContentSize(NSSize(width: 1000, height: 700))
    for _ in 0..<5 {
        content.layoutSubtreeIfNeeded()
        await Task.yield()
    }
    let resized = content.convert(close.bounds, from: close)
    let resizedTop = content.isFlipped ? resized.minY : content.bounds.height - resized.maxY
    #expect(abs(resized.minX - 18) < 1)
    #expect(abs(resizedTop - 18) < 1)
}

@MainActor
@Test func legacyLocalVoiceSwitchStaysOffEvenWhenPreviouslySavedOn() throws {
    let suite = "ai.freefall.settings-local-voice-tests"
    let store = try #require(UserDefaults(suiteName: suite))
    store.removePersistentDomain(forName: suite)
    defer { store.removePersistentDomain(forName: suite) }
    store.set(true, forKey: "voiceLocal")
    let state = AppState(store: store)
    #expect(!state.voiceLocal)
    #expect(!store.bool(forKey: "voiceLocal"))
}
