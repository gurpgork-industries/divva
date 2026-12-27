import AppKit
import DivvaCore
import SwiftUI

struct ShortcutRecorder: View {
    let combo: KeyCombo?
    let hotKeys: HotKeyCenter
    let onChange: (KeyCombo?) -> Void

    @State private var monitor: Any?

    var body: some View {
        Button { monitor == nil ? start() : stop() } label: {
            Text(monitor != nil ? "Type shortcut…" : combo?.label ?? "Record Shortcut")
                .padding(.trailing, combo != nil && monitor == nil ? 18 : 0)
        }
        .overlay(alignment: .trailing) {
            if combo != nil, monitor == nil {
                Button { onChange(nil) } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .padding(.trailing, 6)
                .help("Clear shortcut")
                .accessibilityLabel("Clear shortcut")
            }
        }
        .onDisappear(perform: stop)
        .onReceive(hotKeys.cancelRecording, perform: stop)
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
        case .usedByPreset(let name): "This shortcut is already used by “\(name)”."
        }
    }
}
