import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {
    init(store: PreferencesStore, hotKeys: HotKeyCenter) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(store: store, hotKeys: hotKeys)))
        window.title = "Divva Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .moveToActiveSpace
        window.center()
        super.init(window: window)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
