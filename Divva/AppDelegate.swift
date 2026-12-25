import AppKit
import Combine
import DivvaCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = PreferencesStore()
    private let hotKeys = HotKeyCenter()
    private lazy var grid = GridController(store: store)
    private lazy var settings = SettingsWindowController(store: store, hotKeys: hotKeys)
    private var statusItem: NSStatusItem?
    private var subscriptions: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        grid.openSettings = { [weak self] in self?.settings.show() }

        store.$preferences
            .map(HotKeySet.init)
            .removeDuplicates()
            .sink { [weak self] in self?.register($0) }
            .store(in: &subscriptions)
        store.$preferences
            .map(\.showMenuBarIcon)
            .removeDuplicates()
            .sink { [weak self] in self?.setStatusItemVisible($0) }
            .store(in: &subscriptions)

        if !Accessibility.isTrusted {
            Accessibility.requestPermission()
            settings.show()
        }
    }

    /// Launching Divva again is the way back to settings when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settings.show()
        return false
    }

    private struct HotKeySet: Equatable {
        var grid: KeyCombo?
        var regions: [UUID: KeyCombo]

        init(_ preferences: Preferences) {
            grid = preferences.hotkey
            regions = preferences.regions.reduce(into: [:]) { result, region in
                if region.isGlobal { result[region.id] = region.combo }
            }
        }
    }

    private func register(_ set: HotKeySet) {
        var actions: [KeyCombo: () -> Void] = [:]
        for (id, combo) in set.regions {
            actions[combo] = { [weak self] in self?.grid.applyRegion(id: id) }
        }
        if let combo = set.grid {
            actions[combo] = { [weak self] in self?.grid.toggle() }
        }
        hotKeys.replaceAll(with: actions)
    }

    private func setStatusItemVisible(_ visible: Bool) {
        guard visible else {
            statusItem.map(NSStatusBar.system.removeStatusItem)
            statusItem = nil
            return
        }
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.3x3.topleft.filled", accessibilityDescription: "Divva")
        let menu = NSMenu()
        menu.addItem(makeItem("Show Grid", #selector(showGrid)))
        menu.addItem(makeItem("Settings…", #selector(showSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Divva", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    private func makeItem(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func showGrid() { grid.show() }
    @objc private func showSettings() { settings.show() }

    /// Never visible for a menu bar app, but without it ⌘C, ⌘V, ⌘W and ⌘Q do nothing in settings.
    private func makeMainMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(makeItem("Settings…", #selector(showSettings), key: ","))
        app.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: "Quit Divva", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let main = NSMenu()
        for submenu in [app, edit] {
            let item = NSMenuItem()
            item.submenu = submenu
            main.addItem(item)
        }
        return main
    }
}
