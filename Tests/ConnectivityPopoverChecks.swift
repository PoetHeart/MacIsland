import AppKit

private actor PanelWiFiOperations: WiFiPanelOperating {
    func read(includeName: Bool) async -> WiFiPanelReading { WiFiPanelReading(power: true, name: nil) }
    func setPower(_ enabled: Bool) async -> WiFiPowerResult { fatalError("Popover smoke test must never change Wi-Fi") }
}
@MainActor private final class PanelNameAuthorization: WiFiNameAuthorizing {
    var onChange: (() -> Void)?
    var access: WiFiNameAccess { .notRequested }
    func request() { fatalError("Opening a popover must not request location access") }
}
@MainActor private final class PanelBluetoothRadio: BluetoothRadioReading {
    var authorization: BluetoothAccess { .notRequested }
    var isPoweredOn: Bool? { nil }
    func observe(request: Bool, onChange: @escaping () -> Void) {
        precondition(!request, "Opening a popover must not request Bluetooth access")
    }
    func stop() {}
}
private final class PanelPairedDevices: PairedBluetoothReading {
    func paired() -> [BluetoothDeviceItem] { fatalError("Unapproved Bluetooth devices must not be read") }
    func write(connected: Bool, id: String) -> BluetoothWriteResult { fatalError("Popover smoke test must not control devices") }
}

@MainActor
func checkConnectivityPopover() async throws {
    NSApp.setActivationPolicy(.accessory)
    NSApp.finishLaunching()
    let nameAuth = PanelNameAuthorization()
    let wifi = WiFiController(operations: PanelWiFiOperations(), authorization: nameAuth)
    let bluetooth = BluetoothController(radio: PanelBluetoothRadio(), reader: PanelPairedDevices())
    let suite = "MacIsland.PanelSmoke.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = IslandSettings(defaults: defaults)
    settings.animationsEnabled = false
    let status = SystemStatusMonitor()
    let controller = StatusPopoverController(settings: settings, status: status, wifi: wifi, bluetooth: bluetooth,
                                             openSettings: {})
    let item = NSStatusBar.system.statusItem(withLength: 30)
    var fallbackWindow: NSWindow?
    defer {
        controller.shutdown()
        NSStatusBar.system.removeStatusItem(item)
        fallbackWindow?.orderOut(nil)
    }
    guard let button = item.button else { fatalError("No status button") }
    button.image = StatusIconRenderer.image(for: .unknown)
    @MainActor func stepMainRunLoop() {
        _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
    }
    @MainActor func pumpAppKitEvents(for duration: TimeInterval) async throws {
        let deadline = Date().addingTimeInterval(duration)
        while Date() < deadline {
            stepMainRunLoop()
            try await Task.sleep(for: .milliseconds(10))
        }
    }
    try await pumpAppKitEvents(for: 0.1)
    let anchor: NSView
    if let window = button.window, window.isVisible, window.frame.height > 0 {
        anchor = button
    } else {
        // When the CLI runner lacks a menu bar slot (zero-height NSStatusBarWindow), anchor to a host window.
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 60, height: 40),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 30, height: 22))
        window.contentView = view
        window.orderFront(nil)
        fallbackWindow = window
        anchor = view
    }
    controller.show(relativeTo: anchor)
    try await pumpAppKitEvents(for: 0.2)
    precondition(controller.isShown, "The native connections panel must open")
    precondition(wifi.isPowerOn == true && wifi.nameAccess == .notRequested)
    precondition(bluetooth.authorization == .notRequested)
    controller.close()
    for _ in 0..<20 {
        if !controller.isShown { break }
        try await pumpAppKitEvents(for: 0.05)
    }
    precondition(!controller.isShown, "The native panel must close")
    controller.show(relativeTo: anchor)
    try await pumpAppKitEvents(for: 0.2)
    precondition(controller.isShown, "A dismissed native panel must reopen")
    controller.close()
    print("PASS: native material popover opens, closes and reopens without requesting connectivity permissions")
}
