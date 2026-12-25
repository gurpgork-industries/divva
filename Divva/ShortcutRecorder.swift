import AppKit
import DivvaCore
import SwiftUI

struct ShortcutRecorder: View {
    let combo: KeyCombo?
    let hotKeys: HotKeyCenter
    let onChange: (KeyCombo?) -> Void

    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 4) {
            Button(monitor != nil ? "Type shortcut…" : combo?.label ?? "Record Shortcut") {
                monitor == nil ? start() : stop()
            }
            .frame(minWidth: 130)
            if combo != nil, monitor == nil {
                Button { onChange(nil) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear shortcut")
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in stop() }
    }

    private func start() {
        hotKeys.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let pressed = KeyCombo(event: event)
            stop()
            if pressed.keyCode != KeyCombo.escapeKeyCode { onChange(pressed) }
            return nil
        }
    }

    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        hotKeys.resume()
    }
}

extension ShortcutProblem {
    var message: String {
        switch self {
        case .needsModifier: "Global shortcuts need ⌘, ⌥ or ⌃, or a function key."
        case .reserved: "Esc is reserved for closing the grid."
        case .usedByGridHotkey: "This shortcut already opens the grid."
        case .usedByRegion(let name): "This shortcut is already used by “\(name)”."
        }
    }
}
