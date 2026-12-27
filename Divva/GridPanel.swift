import AppKit
import DivvaCore

/// One grid per display. Non-activating, so the target app keeps focus while this takes keyboard input.
final class GridPanel: NSPanel {
    let gridView: GridView
    let targetScreen: NSScreen
    var onClose: () -> Void = {}
    var onSettings: () -> Void = {}
    private let icon = NSImageView()
    private let heading = NSTextField(labelWithString: "")

    init(screen: NSScreen, grid: GridSize) {
        targetScreen = screen
        gridView = GridView(grid: grid)
        let padding: CGFloat = 14
        let header: CGFloat = 40
        let gridWidth: CGFloat = 300
        let gridHeight = min(max(gridWidth * screen.visibleFrame.height / max(screen.visibleFrame.width, 1), 150), 420)
        let size = NSSize(width: gridWidth + padding * 2, height: gridHeight + header + padding)
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)

        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        background.material = .popover
        background.state = .active
        background.maskImage = Self.roundedMask(radius: 14)
        contentView = background

        let headerY = size.height - header + (header - 20) / 2 - 2
        let close = makeButton("xmark.circle.fill", "Close", #selector(closePressed))
        close.frame = NSRect(x: padding, y: headerY, width: 20, height: 20)
        let settings = makeButton("gearshape.fill", "Settings", #selector(settingsPressed))
        settings.frame = NSRect(x: size.width - padding - 20, y: headerY, width: 20, height: 20)

        heading.font = .systemFont(ofSize: 13, weight: .semibold)
        heading.lineBreakMode = .byTruncatingTail
        heading.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let headingRow = NSStackView(views: [icon, heading])
        headingRow.spacing = 6
        headingRow.translatesAutoresizingMaskIntoConstraints = false
        gridView.frame = NSRect(x: padding, y: padding, width: gridWidth, height: gridHeight)
        [close, settings, headingRow, gridView].forEach(background.addSubview)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
            headingRow.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            headingRow.centerYAnchor.constraint(equalTo: background.bottomAnchor, constant: -(headerY + 10)),
            headingRow.widthAnchor.constraint(lessThanOrEqualToConstant: gridWidth - 60),
        ])

        let visible = screen.visibleFrame
        setFrameOrigin(NSPoint(x: (visible.midX - size.width / 2).rounded(), y: (visible.midY - size.height / 2).rounded()))
    }

    // Borderless windows refuse keyboard input by default.
    override var canBecomeKey: Bool { true }

    func showTarget(_ target: WindowTarget?) {
        icon.image = target?.app.icon
        icon.isHidden = target == nil
        heading.stringValue = target.map { $0.app.localizedName ?? "Unknown app" } ?? "No window to resize"
    }

    func showMessage(_ message: String) {
        icon.isHidden = true
        heading.stringValue = message
        heading.toolTip = message
    }

    private func makeButton(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage()
        let button = NSButton(image: image, target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = label
        return button
    }

    @objc private func closePressed() { onClose() }
    @objc private func settingsPressed() { onSettings() }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

/// Outlines where the window will land.
final class PreviewWindow: NSWindow {
    private let preview = PreviewView()

    var fillOpacity: Double {
        get { preview.fillOpacity }
        set { preview.fillOpacity = newValue }
    }

    init() {
        super.init(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        contentView = preview
    }
}

private final class PreviewView: NSView {
    var fillOpacity = Preferences().previewOpacity { didSet { if fillOpacity != oldValue { needsDisplay = true } } }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 10, yRadius: 10)
        NSColor.controlAccentColor.withAlphaComponent(fillOpacity).setFill()
        path.fill()
        NSColor.controlAccentColor.setStroke()
        path.lineWidth = 3
        path.stroke()
    }
}
