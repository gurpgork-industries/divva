import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private static let gridTab = 1
    private let overlay: GridOverlayWindow
    private let hotKeys: HotKeyCenter

    init(store: PreferencesStore, hotKeys: HotKeyCenter) {
        overlay = GridOverlayWindow(store: store)
        self.hotKeys = hotKeys
        // Toolbar tabs rather than SwiftUI's TabView, which draws a border around the form's own cards.
        let tabs = SettingsTabs()
        tabs.tabStyle = .toolbar
        tabs.addTabViewItem(Self.tab("General", "gearshape", height: 370, GeneralSettings(store: store, hotKeys: hotKeys)))
        tabs.addTabViewItem(Self.tab("Grid", "square.grid.3x3", height: 380, GridSettings(store: store)))
        tabs.addTabViewItem(Self.tab("Presets", "keyboard", height: 460, PresetSettings(store: store, hotKeys: hotKeys)))

        let window = NSWindow(contentViewController: tabs)
        window.title = "Divva Settings"
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .moveToActiveSpace
        super.init(window: window)
        window.delegate = self
        tabs.onSelect = { [weak self] in self?.updateOverlay() }
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(updateOverlay), name: name, object: nil)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }

    func show() {
        if let window, !window.isVisible {
            // Centring needs the final size.
            (window.contentViewController as? SettingsTabs)?.fitWindow(animated: false)
            window.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        updateOverlay()
    }

    func windowDidChangeScreen(_ notification: Notification) { updateOverlay() }
    func windowWillClose(_ notification: Notification) {
        hotKeys.cancelRecording.send()
        overlay.orderOut(nil)
    }

    @objc private func updateOverlay() {
        guard let window, window.isVisible, NSApp.isActive,
              (window.contentViewController as? SettingsTabs)?.selectedTabViewItemIndex == Self.gridTab else {
            return overlay.orderOut(nil)
        }
        overlay.show(behind: window)
    }

    private static func tab(_ title: String, _ symbol: String, height: CGFloat, _ view: some View) -> NSTabViewItem {
        let controller = NSHostingController(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity))
        controller.sizingOptions = []
        controller.preferredContentSize = NSSize(width: 520, height: height)
        // The window takes its title from the selected tab, and would otherwise say "Untitled".
        controller.title = "Divva Settings"
        let item = NSTabViewItem(viewController: controller)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        return item
    }
}

/// Resizes the window to each tab's preferred size, which NSTabViewController leaves to its owner.
private final class SettingsTabs: NSTabViewController {
    var onSelect: () -> Void = {}

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        fitWindow(animated: view.window?.isVisible == true)
        onSelect()
    }

    func fitWindow(animated: Bool) {
        guard let window = view.window, tabViewItems.indices.contains(selectedTabViewItemIndex),
              let size = tabViewItems[selectedTabViewItemIndex].viewController?.preferredContentSize else { return }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        // Keep the title bar where it is, so the window grows and shrinks at the bottom.
        frame.origin = NSPoint(x: window.frame.midX - frame.width / 2, y: window.frame.maxY - frame.height)
        window.setFrame(frame, display: true, animate: animated)
    }
}
