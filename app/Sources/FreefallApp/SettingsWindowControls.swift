import AppKit
import SwiftUI

/// AppKit's real traffic lights, without a shared background. AppKit also owns
/// their coloured/grey appearance as the window becomes active or inactive.
struct SettingsWindowControls: NSViewRepresentable {
    func makeNSView(context: Context) -> ControlsHost { ControlsHost() }
    func updateNSView(_ nsView: ControlsHost, context: Context) { nsView.refreshPlacement() }

    /// AppKit rebuilds the titlebar when its style/visibility changes. Install
    /// after that configuration, not just when SwiftUI first attaches its view.
    static func finishWindowConfiguration(_ window: NSWindow) {
        window.contentView?.layoutSubtreeIfNeeded()
        func visit(_ view: NSView) {
            if let controls = view as? ControlsHost { controls.refreshPlacement() }
            for child in view.subviews { visit(child) }
        }
        if let content = window.contentView { visit(content) }
    }

    final class ControlsHost: NSView {
        private let buttons = ButtonContainer()
        private var installed = false
        private var observers: [NSObjectProtocol] = []

        deinit {
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            refreshPlacement()
            guard let window, observers.isEmpty else { return }
            for notification in [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification] {
                observers.append(NotificationCenter.default.addObserver(
                    forName: notification, object: window, queue: .main
                ) { [weak self] _ in
                    DispatchQueue.main.async { self?.refreshPlacement() }
                })
            }
        }

        func refreshPlacement() {
            guard let window, !window.styleMask.contains(.fullScreen) else { return }
            let controls = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
                .compactMap { window.standardWindowButton($0) }
            guard controls.count == 3 else { return }

            if !installed {
                buttons.frame = bounds
                buttons.autoresizingMask = [.width, .height]
                addSubview(buttons)
                installed = true
            }
            buttons.controls = controls
            for button in controls {
                let originalSize = button.bounds.size
                button.translatesAutoresizingMaskIntoConstraints = true
                if button.superview !== buttons { buttons.addSubview(button) }
                button.setFrameSize(NSSize(width: 14, height: 14))
                button.setBoundsSize(originalSize)
            }
            buttons.needsLayout = true
            buttons.layoutSubtreeIfNeeded()
        }
    }

    final class ButtonContainer: NSView {
        var controls: [NSButton] = []

        override func layout() {
            super.layout()
            for (index, button) in controls.enumerated() {
                button.setFrameOrigin(NSPoint(x: CGFloat(index) * 23,
                                              y: (bounds.height - 14) / 2))
            }
        }
    }
}
