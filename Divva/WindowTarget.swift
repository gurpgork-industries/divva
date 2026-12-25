import AppKit
import ApplicationServices
import DivvaCore

enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestPermission() {
        // The SDK constant for this key is a mutable global, which Swift 6 rejects.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }
}

enum WindowError: LocalizedError {
    case fullScreen
    case notMovable
    case refused(AXError)

    var errorDescription: String? {
        switch self {
        case .fullScreen: "Leave full screen to resize this window"
        case .notMovable: "This window can't be moved"
        case .refused(let error): "The app refused to resize its window (error \(error.rawValue))"
        }
    }
}

/// Another app's window, controlled through the Accessibility API. All frames use AppKit coordinates.
struct WindowTarget {
    let app: NSRunningApplication
    private let window: AXUIElement

    static func focused(in app: NSRunningApplication) -> WindowTarget? {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        // The default is six seconds, long enough for a hung app to look like Divva froze.
        AXUIElementSetMessagingTimeout(element, 1)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let value = element.value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() {
                let window = value as! AXUIElement
                AXUIElementSetMessagingTimeout(window, 1)
                return WindowTarget(app: app, window: window)
            }
        }
        return nil
    }

    var frame: CGRect? {
        guard let position = window.point(kAXPositionAttribute), let size = window.size(kAXSizeAttribute) else { return nil }
        return ScreenGeometry.flip(CGRect(origin: position, size: size), primaryHeight: Self.primaryHeight)
    }

    func move(to frame: CGRect, within visibleFrame: CGRect) throws {
        if window.value("AXFullScreen") as? Bool == true { throw WindowError.fullScreen }
        guard window.isSettable(kAXPositionAttribute) else { throw WindowError.notMovable }

        // Chrome and Electron animate or ignore resizes while this flag is on, so switch it off briefly.
        let application = AXUIElementCreateApplication(app.processIdentifier)
        let enhanced = "AXEnhancedUserInterface"
        let wasEnhanced = application.value(enhanced) as? Bool == true
        if wasEnhanced { AXUIElementSetAttributeValue(application, enhanced as CFString, kCFBooleanFalse) }
        defer { if wasEnhanced { AXUIElementSetAttributeValue(application, enhanced as CFString, kCFBooleanTrue) } }

        let resizable = window.isSettable(kAXSizeAttribute)
        if !resizable, let size = self.frame?.size {
            let centered = ScreenGeometry.nudge(ScreenGeometry.center(size, in: frame), into: visibleFrame)
            return try check(window.set(ScreenGeometry.flip(centered, primaryHeight: Self.primaryHeight).origin))
        }

        let goal = ScreenGeometry.flip(frame, primaryHeight: Self.primaryHeight)
        // Apps limit the size to the display the window is on, so size it again after it has moved.
        if resizable { window.set(goal.size) }
        try check(window.set(goal.origin))
        if resizable { try check(window.set(goal.size)) }

        // Windows with a minimum size can end up larger than asked and hang off the display.
        if let actual = self.frame, actual.width > frame.width + 1 || actual.height > frame.height + 1 {
            let nudged = ScreenGeometry.nudge(actual, into: visibleFrame)
            if nudged != actual {
                try check(window.set(ScreenGeometry.flip(nudged, primaryHeight: Self.primaryHeight).origin))
            }
        }
    }

    private func check(_ error: AXError) throws {
        if error != .success { throw WindowError.refused(error) }
    }

    private static var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }
}

private extension AXUIElement {
    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success ? value : nil
    }

    func isSettable(_ attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(self, attribute as CFString, &settable) == .success && settable.boolValue
    }

    func point(_ attribute: String) -> CGPoint? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    func size(_ attribute: String) -> CGSize? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    @discardableResult func set(_ point: CGPoint) -> AXError {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else { return .failure }
        return AXUIElementSetAttributeValue(self, kAXPositionAttribute as CFString, value)
    }

    @discardableResult func set(_ size: CGSize) -> AXError {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return .failure }
        return AXUIElementSetAttributeValue(self, kAXSizeAttribute as CFString, value)
    }
}
