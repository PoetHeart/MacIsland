import AppKit
import SwiftUI
import Combine

@MainActor
final class IslandWindowController {
    private(set) var panel: IslandPanel?
    private(set) var model: IslandModel?
    private var pointerTimer: Timer?
    private var pointerTimerInterval: TimeInterval = 0
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localEscapeMonitor: Any?
    private var globalEscapeMonitor: Any?
    private var surfacePath = Path()
    private var transition: Task<Void, Never>?
    private(set) var displaySize: CGSize = .zero
    private var pointerInside = false
    private var presentingDrag = false
    private let dragPreview = WindowPreviewController()
    private var mouseReleasedAt: Date?
    private var isVisible = false
    private var isSleeping = false
    private var generation = UUID()
    private let settings: IslandSettings
    private let windowActions: WindowActionManager
    private var layoutSettingsSubscription: AnyCancellable?
    private var animationSettingSubscription: AnyCancellable?
    private let idlePollInterval: TimeInterval

    private let pointerLocation: () -> CGPoint

    init(settings: IslandSettings, idlePollInterval: TimeInterval = 0.25,
         pointerLocation: @escaping () -> CGPoint = { NSEvent.mouseLocation }) {
        self.settings = settings
        self.windowActions = WindowActionManager(settings: settings)
        self.idlePollInterval = idlePollInterval
        self.pointerLocation = pointerLocation
        layoutSettingsSubscription = Publishers.CombineLatest3(
            settings.$isVisible, settings.$displaySelection, settings.$hoverEnabled
        )
        .dropFirst()
        .debounce(for: .milliseconds(80), scheduler: RunLoop.main)
        .sink { [weak self] _, _, _ in self?.applySettings() }
        animationSettingSubscription = settings.$animationsEnabled
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in self?.model?.animationsEnabled = enabled }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    private func applySettings() {
        isVisible = settings.isVisible
        rebuildWindow()
    }

    func requestWindowControlPermission() { windowActions.requestPermission() }

    func show() {
        if !settings.isVisible { settings.isVisible = true }
        isVisible = true
        rebuildWindow()
    }

    func hide() {
        if settings.isVisible { settings.isVisible = false }
        isVisible = false
        stopTracking()
        panel?.ignoresMouseEvents = true
        panel?.orderOut(nil)
    }

    private func rebuildWindow() {
        stopTracking()
        panel?.orderOut(nil)
        generation = UUID()
        guard isVisible, !isSleeping, let screen = DisplayCatalog.screen(for: settings.displaySelection) else { return }
        let geometry = ScreenGeometry(screen: screen)
        let model = IslandModel(geometry: geometry, animationsEnabled: settings.animationsEnabled)
        let panel = IslandPanel(frame: geometry.panelFrame)
        self.model = model
        self.panel = panel
        displaySize = geometry.size(for: .idle)
        surfacePath = IslandOutline().path(in: CGRect(origin: .zero, size: displaySize))
        let currentGeneration = generation
        let view = IslandView(model: model, windowActions: windowActions) { [weak self] size in
            guard let self, self.generation == currentGeneration else { return }
            self.displaySize = size
            self.surfacePath = IslandOutline().path(in: CGRect(origin: .zero, size: size))
        }
        panel.contentView = IslandHostingView(rootView: view)
        panel.orderFrontRegardless()
        startTracking()
    }

    private func startTracking() {
        guard settings.hoverEnabled else { return }
        // React immediately to mouse movement; keep a low-frequency fallback for stationary pointers.
        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged]
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated { self?.handleMouseEvent(type: type) }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated { self?.handleMouseEvent(type: type) }
            return event
        }
        schedulePointerTimer(interval: idlePollInterval)
        checkPointer()
    }

    private func schedulePointerTimer(interval: TimeInterval) {
        let clamped = max(1.0 / 30.0, interval)
        if pointerTimer != nil, abs(pointerTimerInterval - clamped) < 0.001 { return }
        pointerTimer?.invalidate()
        pointerTimerInterval = clamped
        let timer = Timer(timeInterval: clamped, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPointer() }
        }
        timer.tolerance = clamped >= 0.2 ? 0.05 : 0.005
        RunLoop.main.add(timer, forMode: .common)
        pointerTimer = timer
    }

    private func startEscapeMonitor() {
        guard localEscapeMonitor == nil, globalEscapeMonitor == nil else { return }
        globalEscapeMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return }
            MainActor.assumeIsolated { self?.cancelDragOnEscape() }
        }
        localEscapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            MainActor.assumeIsolated { self?.cancelDragOnEscape() }
            return event
        }
    }

    private func stopEscapeMonitor() {
        if let monitor = globalEscapeMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localEscapeMonitor { NSEvent.removeMonitor(monitor) }
        globalEscapeMonitor = nil
        localEscapeMonitor = nil
    }

    private func cancelDragOnEscape() {
        guard windowActions.isTrackingDrag else { return }
        dragPreview.hide()
        windowActions.cancelDrag()
        presentingDrag = false
        stopEscapeMonitor()
        transition?.cancel()
        model?.state = .idle
        updatePointerTimerCadence()
    }

    private func handleMouseEvent(type: NSEvent.EventType) {
        let mouse = pointerLocation()
        switch type {
        case .leftMouseDown:
            mouseReleasedAt = nil
            windowActions.noteMouseDown(at: mouse)
        case .leftMouseDragged:
            windowActions.sampleDrag(at: mouse)
            if windowActions.isWindowDrag { startEscapeMonitor() }
        case .leftMouseUp:
            dragPreview.hide()
            stopEscapeMonitor()
            if let geometry = model?.geometry {
                let action = presentingDrag && windowActions.isWindowDrag ? WindowDragGeometry.selection(at: mouse, geometry: geometry) : nil
                windowActions.finishDrag(action: action, destination: geometry.screenFrame)
            }
            presentingDrag = false
            pointerInside = false
        default: break
        }
        checkPointer()
    }

    private func stopTracking() {
        dragPreview.hide()
        windowActions.cancelDrag()
        presentingDrag = false
        mouseReleasedAt = nil
        stopEscapeMonitor()
        if let monitor = globalMouseMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localMouseMonitor { NSEvent.removeMonitor(monitor) }
        globalMouseMonitor = nil
        localMouseMonitor = nil
        pointerTimer?.invalidate()
        pointerTimer = nil
        pointerTimerInterval = 0
        transition?.cancel()
        transition = nil
        pointerInside = false
    }

    private func updatePointerTimerCadence() {
        guard pointerTimer != nil else { return }
        let needsFastPolling = (model?.state ?? .idle) != .idle || windowActions.isTrackingDrag || pointerInside
        schedulePointerTimer(interval: needsFastPolling ? (1.0 / 30.0) : idlePollInterval)
    }

    @objc private func checkPointer() {
        guard isVisible, !isSleeping, let panel, let model else { return }
        guard settings.hoverEnabled else {
            panel.ignoresMouseEvents = true
            return
        }
        let mouse = pointerLocation()
        if windowActions.isTrackingDrag {
            if NSEvent.pressedMouseButtons & 1 == 0 {
                // Give queued mouse-up delivery a short grace period before cancelling a lost event.
                if mouseReleasedAt == nil { mouseReleasedAt = Date() }
                if Date().timeIntervalSince(mouseReleasedAt!) < 0.15 { return }
                windowActions.cancelDrag()
                dragPreview.hide()
                stopEscapeMonitor()
                presentingDrag = false
            } else {
                mouseReleasedAt = nil
                windowActions.sampleDrag(at: mouse)
                if windowActions.isWindowDrag { startEscapeMonitor() }
                let nearTop = CGRect(x: model.geometry.centerX - model.geometry.size(for: .expanded).width / 2,
                                     y: model.geometry.top - model.geometry.notchSize.height - 64,
                                     width: model.geometry.size(for: .expanded).width, height: model.geometry.notchSize.height + 64)
                if windowActions.isWindowDrag && (nearTop.contains(mouse) || model.geometry.containsActivationPoint(mouse)) {
                    presentingDrag = true
                }
                panel.ignoresMouseEvents = true
                if presentingDrag && windowActions.isWindowDrag {
                    transition?.cancel()
                    model.state = .expanded
                    let selection = WindowDragGeometry.selection(at: mouse, geometry: model.geometry)
                    if windowActions.dragSelection != selection { windowActions.dragSelection = selection }
                    if let selection {
                        dragPreview.show(frame: WindowLayout.previewFrame(for: selection,
                            visibleFrame: model.geometry.visibleFrame,
                            primaryTop: NSScreen.screens.first?.frame.maxY ?? 0,
                            centerRatio: settings.effectiveCenterRatio), animated: settings.animationsEnabled)
                    } else { dragPreview.hide() }
                } else {
                    dragPreview.hide()
                    windowActions.dragSelection = nil
                }
                updatePointerTimerCadence()
                return
            }
        }
        let local = CGPoint(x: mouse.x - (model.geometry.centerX - displaySize.width / 2), y: model.geometry.top - mouse.y)
        let onSurface = model.state != .idle
            && surfacePath.contains(local)
        let inside = model.geometry.containsActivationPoint(mouse) || onSurface
        // The invisible trigger observes the pointer but never blocks clicks underneath.
        panel.ignoresMouseEvents = !onSurface
        guard inside != pointerInside else {
            updatePointerTimerCadence()
            return
        }
        pointerInside = inside
        updatePointerTimerCadence()
        transition?.cancel()
        transition = Task { [weak self] in
            guard let self, let model = self.model else { return }
            do {
                if inside {
                    self.windowActions.captureTarget()
                    // Re-entering an expanded island cancels collapse without shrinking it first.
                    if model.state != .expanded {
                        model.state = .compact
                        try await Task.sleep(for: .seconds(self.settings.effectiveHoverDelay))
                        model.state = .expanded
                    }
                } else {
                    // Debounce the edge so the spring and small pointer movements cannot flicker.
                    try await Task.sleep(for: .milliseconds(150))
                    // Collapse in one continuous motion instead of pausing at Compact.
                    model.state = .idle
                }
                self.updatePointerTimerCadence()
            } catch { /* Re-entry, hiding, or display changes cancel the pending transition. */ }
        }
    }

    @objc private func screensChanged() { if isVisible { rebuildWindow() } }
    @objc private func willSleep() {
        isSleeping = true
        stopTracking()
        panel?.orderOut(nil)
    }
    @objc private func didWake() {
        isSleeping = false
        if isVisible { rebuildWindow() }
    }

    func shutdown() {
        stopTracking()
        layoutSettingsSubscription = nil
        animationSettingSubscription = nil
        panel?.orderOut(nil)
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    deinit {
        if let monitor = globalEscapeMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localEscapeMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = globalMouseMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localMouseMonitor { NSEvent.removeMonitor(monitor) }
        pointerTimer?.invalidate()
        transition?.cancel()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
}
