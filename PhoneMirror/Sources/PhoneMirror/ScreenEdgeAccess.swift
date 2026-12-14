// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import MirrorCore

/// Bring the live mirror to the pointer without requiring a click or a keyboard shortcut.
/// Normal window visits never change focus on exit. No keyboard events are monitored.
@MainActor
final class ScreenEdgeAccess {
    private let edge: ScreenEdge
    private let view: MirrorView
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var dwell: Task<Void, Never>?
    private var activation: (app: NSRunningApplication, deadline: ContinuousClock.Instant)?
    private var previousApp: NSRunningApplication?

    init(edge: ScreenEdge, view: MirrorView) {
        self.edge = edge
        self.view = view
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown,
                                            .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .scrollWheel]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
            self?.observe(event.type)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.observe(event.type)
            return event
        }
    }

    isolated deinit {
        dwell?.cancel()
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    }

    private func observe(_ type: NSEvent.EventType) {
        guard type == .mouseMoved else {
            cancelDwell()
            return
        }
        if previousApp != nil {
            guard let window = view.window, window.isKeyWindow, let screen = window.screen,
                  edge.crossedBack(NSEvent.mouseLocation, in: view.videoFrameOnScreen, on: screen.frame)
            else { return }
            returnToMac()
            return
        }
        guard let screen = entryScreen else {
            cancelDwell()
            return
        }
        guard !NSApp.isActive, dwell == nil, let app = NSWorkspace.shared.frontmostApplication else { return }
        let delay = AppSettings.shared.edgeDelay
        dwell = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(delay.rawValue))
            guard !Task.isCancelled, let self else { return }
            dwell = nil
            guard app.isActive, !NSApp.isActive, entryScreen == screen else { return }
            // Activation can be asynchronous or denied. Only move the pointer once
            // this window actually has focus, never on a later manual activation.
            activation = (app, .now + .seconds(1))
            view.window?.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
    }

    /// Check again at the end of the dwell: the window, focus or display may have changed.
    private var entryScreen: NSScreen? {
        guard !NSApp.isHidden, NSApp.modalWindow == nil,
              NSEvent.pressedMouseButtons == 0,
              let window = view.window, window.isVisible, !window.isMiniaturized,
              window.isOnActiveSpace, window.attachedSheet == nil,
              let screen = window.screen,
              edge.accepts(NSEvent.mouseLocation, on: screen.frame, screens: NSScreen.screens.map(\.frame))
        else { return nil }
        return screen
    }

    func windowBecameKey() {
        guard let activation else { return }
        self.activation = nil
        guard .now <= activation.deadline, let screen = entryScreen,
              let window = view.window, let primary = NSScreen.screens.first else { return }
        let video = view.videoFrameOnScreen.intersection(screen.visibleFrame)
        guard !video.isEmpty else { return }
        let target = edge.landingPoint(from: NSEvent.mouseLocation, on: screen.frame, in: video)
        // Quartz uses a top-left origin on the primary display. Both APIs use points.
        let quartz = CGPoint(x: target.x, y: primary.frame.maxY - target.y)
        guard CGWarpMouseCursorPosition(quartz) == .success else { return }
        previousApp = activation.app
        window.makeFirstResponder(view)
    }

    /// Escape is local to an edge visit. Leave ordinary Escape and drag gestures to the iPhone.
    @discardableResult
    func returnToMac() -> Bool {
        guard let app = previousApp, NSEvent.pressedMouseButtons == 0 else { return false }
        cancelVisit()
        NSApp.yieldActivation(to: app)
        app.activate(from: .current, options: [])
        return true
    }

    private func cancelDwell() {
        dwell?.cancel()
        dwell = nil
        activation = nil
    }

    func cancelVisit() {
        cancelDwell()
        guard previousApp != nil else { return }
        previousApp = nil
        view.endEdgeVisit()
    }
}
