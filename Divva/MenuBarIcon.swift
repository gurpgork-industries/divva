import AppKit

/// The app icon's 4x4 grid as a template image, so macOS tints it to suit the menu bar.
enum MenuBarIcon {
    static func make() -> NSImage {
        // Whole-point cells and gaps stay sharp on 1x displays too.
        let cell: CGFloat = 3, gap: CGFloat = 1, side = 4 * cell + 3 * gap
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            for row in 0..<4 {
                for column in 0..<4 {
                    let highlighted = (1...2).contains(column) && row <= 2
                    NSColor(white: 0, alpha: highlighted ? 1 : 0.35).setFill()
                    let origin = NSPoint(x: CGFloat(column) * (cell + gap), y: CGFloat(row) * (cell + gap))
                    NSBezierPath(roundedRect: NSRect(origin: origin, size: NSSize(width: cell, height: cell)),
                                 xRadius: 0.75, yRadius: 0.75).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Divva"
        return image
    }
}
