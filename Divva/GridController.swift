import AppKit
import DivvaCore
import os

/// Runs the hotkey → grid → drag → resize flow.
final class GridController {
    var openSettings: () -> Void = {}

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Divva", category: "grid")
    private static let optionKeyCodes: Set<UInt16> = [58, 61]
    private let store: PreferencesStore
    private let preview = PreviewWindow()
    private var panels: [GridPanel] = []
    private var monitors: [Any] = []
    private var target: WindowTarget?
    private var baseGrid = Preferences().defaultGrid
    private var isSubdivided = false
    /// The last app that wasn't Divva, for when Divva's own settings are in front.
    private var lastApp: NSRunningApplication?
    /// Lets a repeated shortcut continue to the next display.
    private var lastApplied: (region: UUID, frame: CGRect)?

    private var preferences: Preferences { store.preferences }
    private var grid: GridSize { isSubdivided ? baseGrid.subdivided : baseGrid }

    init(store: PreferencesStore) {
        self.store = store
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        rememberFrontmostApp()
    }

    func toggle() {
        panels.isEmpty ? show() : hide()
    }

    func show() {
        guard panels.isEmpty, checkPermission() else { return }
        // Before any panel appears, so focus can't have moved.
        target = currentTarget()
        baseGrid = preferences.resetGridOnOpen ? preferences.defaultGrid : preferences.lastGrid
        isSubdivided = false

        panels = NSScreen.screens.map(makePanel)
        panels.forEach { $0.orderFrontRegardless() }
        let mouse = NSEvent.mouseLocation
        (panels.first { $0.targetScreen.frame.contains(mouse) } ?? panels.first)?.makeKey()
        installMonitors()
    }

    func hide() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        preview.orderOut(nil)
        panels.forEach { $0.orderOut(nil) }
        panels = []
        target = nil
    }

    func applyRegion(id: UUID) {
        guard let region = preferences.regions.first(where: { $0.id == id }), checkPermission() else { return }
        guard let target = target ?? currentTarget(), let current = target.frame else {
            return report("No window to resize")
        }
        let screens = NSScreen.screens
        guard var index = ScreenGeometry.screenIndex(for: current, in: screens.map(\.frame)) else { return }
        // Compare with where the window ended up, since apps may not honour the exact size.
        if preferences.cycleScreens, let last = lastApplied, last.region == id, last.frame == current {
            index = (index + 1) % screens.count
        }
        if move(target, to: region.selection, in: region.grid, on: screens[index]) {
            lastApplied = target.frame.map { (id, $0) }
            if !preferences.keepPanelOpen { hide() }
        }
    }

    // MARK: Panels

    private func makePanel(for screen: NSScreen) -> GridPanel {
        let panel = GridPanel(screen: screen, grid: grid)
        panel.showTarget(target)
        panel.onClose = { [weak self] in self?.hide() }
        panel.onSettings = { [weak self] in
            self?.hide()
            self?.openSettings()
        }
        panel.gridView.onPreview = { [weak self] in self?.showPreview($0, on: screen) }
        panel.gridView.onCommit = { [weak self] in self?.commit($0, on: screen) }
        return panel
    }

    private func showPreview(_ selection: GridSelection?, on screen: NSScreen) {
        guard preferences.showPreview, !panels.isEmpty, let selection else { return preview.orderOut(nil) }
        preview.setFrame(frame(for: selection, in: grid, on: screen), display: true)
        preview.orderFrontRegardless()
    }

    private func commit(_ selection: GridSelection, on screen: NSScreen) {
        // Shift does the opposite of the setting, for one resize.
        let staysOpen = preferences.keepPanelOpen != NSEvent.modifierFlags.contains(.shift)
        guard let target else { return report("No window to resize") }
        let moved = move(target, to: selection, in: grid, on: screen)
        if moved && !staysOpen { hide() }
    }

    private func setGrid(_ size: GridSize) {
        baseGrid = size
        store.preferences.lastGrid = size
        panels.forEach { $0.gridView.grid = grid }
    }

    // MARK: Moving windows

    private func frame(for selection: GridSelection, in grid: GridSize, on screen: NSScreen) -> CGRect {
        Layout.frame(for: selection, in: grid, visibleFrame: screen.visibleFrame, margins: preferences.activeMargins)
    }

    private func move(_ target: WindowTarget, to selection: GridSelection, in grid: GridSize, on screen: NSScreen) -> Bool {
        do {
            try target.move(to: frame(for: selection, in: grid, on: screen), within: screen.visibleFrame)
            return true
        } catch {
            report(error.localizedDescription)
            return false
        }
    }

    private func report(_ message: String) {
        Self.log.error("\(message)")
        NSSound.beep()
        panels.forEach { $0.showMessage(message) }
    }

    private func checkPermission() -> Bool {
        if Accessibility.isTrusted { return true }
        hide()
        Accessibility.requestPermission()
        openSettings()
        return false
    }

    // MARK: Target

    private func currentTarget() -> WindowTarget? {
        rememberFrontmostApp()
        return lastApp.flatMap(WindowTarget.focused)
    }

    private func rememberFrontmostApp() {
        if let app = NSWorkspace.shared.frontmostApplication, app != .current { lastApp = app }
    }

    @objc private func appActivated() {
        rememberFrontmostApp()
        focusChanged()
    }

    @objc private func screensChanged() { hide() }

    private func focusChanged() {
        guard !panels.isEmpty else { return }
        guard preferences.keepPanelOpen else { return hide() }
        target = currentTarget()
        panels.forEach { $0.showTarget(target) }
    }

    // MARK: Input

    private func installMonitors() {
        let keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, event.window is GridPanel else { return event }
            return handle(event) ? nil : event
        }
        // Global monitors only see clicks in other apps, so clicks on the panels don't arrive here.
        let clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            // The clicked app needs a moment to change its focused window.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self?.focusChanged() }
        }
        monitors = [keys, clicks].compactMap(\.self)
    }

    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if event.type == .flagsChanged {
            // The key code check ignores other modifiers being released while ⌥ is held.
            if flags == .option, Self.optionKeyCodes.contains(event.keyCode) {
                isSubdivided.toggle()
                panels.forEach { $0.gridView.grid = grid }
            }
            return false
        }

        let combo = KeyCombo(event: event)
        if combo.keyCode == KeyCombo.escapeKeyCode {
            let cancelled = panels.filter { $0.gridView.cancelDrag() }
            if cancelled.isEmpty { hide() }
            return true
        }
        if let region = preferences.regions.first(where: { $0.combo == combo }) {
            applyRegion(id: region.id)
            return true
        }
        if flags.subtracting(.shift) == .command {
            let columns = flags.contains(.shift)
            switch event.characters(byApplyingModifiers: []) {
            case "=", "+": resizeGrid(by: 1, columns: columns)
            case "-", "_": resizeGrid(by: -1, columns: columns)
            case ",":
                hide()
                openSettings()
            default: break
            }
        }
        // Swallow everything else, or unhandled keys beep.
        return true
    }

    private func resizeGrid(by amount: Int, columns: Bool) {
        setGrid(GridSize(rows: baseGrid.rows + (columns ? 0 : amount), columns: baseGrid.columns + (columns ? amount : 0)))
    }
}
