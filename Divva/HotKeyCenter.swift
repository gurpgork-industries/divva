import Carbon.HIToolbox
import Combine
import DivvaCore
import os

private nonisolated let hotKeySignature: OSType = 0x4456_5641 // "DVVA"

/// Carbon is still the only public API for hotkeys that work in every app without Input Monitoring permission.
final class HotKeyCenter: ObservableObject {
    /// Shortcuts macOS refused, usually because another app holds them.
    @Published private(set) var rejected: Set<KeyCombo> = []

    /// Sent when settings closes, because SwiftUI views in a closed window get no `onDisappear`.
    let cancelRecording = PassthroughSubject<Void, Never>()

    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Divva", category: "hotkeys")
    private var actions: [KeyCombo: () -> Void] = [:]
    private var handlers: [UInt32: () -> Void] = [:]
    private var references: [EventHotKeyRef] = []
    private var nextID: UInt32 = 1

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetEventDispatcherTarget(), handleHotKey, 1, &type,
                                         Unmanaged.passUnretained(self).toOpaque(), nil)
        if status != noErr { Self.log.fault("Could not install the hotkey handler: \(status)") }
    }

    func replaceAll(with actions: [KeyCombo: () -> Void]) {
        self.actions = actions
        registerAll()
    }

    /// While recording a shortcut, existing hotkeys must reach the recorder instead of firing.
    func suspend() { unregisterAll() }
    func resume() { registerAll() }

    private func registerAll() {
        unregisterAll()
        var failed: Set<KeyCombo> = []
        for (combo, action) in actions {
            var reference: EventHotKeyRef?
            let id = EventHotKeyID(signature: hotKeySignature, id: nextID)
            let status = RegisterEventHotKey(combo.keyCode, combo.modifiers.rawValue, id,
                                             GetEventDispatcherTarget(), 0, &reference)
            if status == noErr, let reference {
                references.append(reference)
                handlers[nextID] = action
            } else {
                Self.log.error("Could not register \(combo.label): \(status)")
                failed.insert(combo)
            }
            nextID += 1
        }
        rejected = failed
    }

    private func unregisterAll() {
        references.forEach { UnregisterEventHotKey($0) }
        references = []
        handlers = [:]
    }

    fileprivate func fire(_ id: UInt32) { handlers[id]?() }
}

private nonisolated func handleHotKey(_: EventHandlerCallRef?, event: EventRef?, context: UnsafeMutableRawPointer?) -> OSStatus {
    var id = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                   nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
    guard status == noErr, id.signature == hotKeySignature, let context else { return OSStatus(eventNotHandledErr) }
    let number = id.id
    let address = UInt(bitPattern: context)
    // Carbon delivers hotkey events on the main thread.
    MainActor.assumeIsolated {
        guard let pointer = UnsafeRawPointer(bitPattern: address) else { return }
        Unmanaged<HotKeyCenter>.fromOpaque(pointer).takeUnretainedValue().fire(number)
    }
    return noErr
}
