import AppKit
import DivvaCore

/// The cell grid, used by both the panel and the saved preset editor.
final class GridView: NSView {
    var grid: GridSize { didSet { if grid != oldValue { refresh() } } }
    /// Shown whenever no drag is in progress, instead of the hovered cell.
    var restingSelection: GridSelection? { didSet { needsDisplay = true } }
    var onPreview: (GridSelection?) -> Void = { _ in }
    var onCommit: (GridSelection) -> Void = { _ in }

    // Points rather than cells, so changing the grid mid-drag keeps the same area.
    private var anchor: CGPoint?
    private var pointer: CGPoint?
    private var ignoresDragUntilMouseUp = false

    init(grid: GridSize) {
        self.grid = grid
        super.init(frame: .zero)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseMoved, .mouseEnteredAndExited],
                                       owner: self))
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Window grid")
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Returns whether there was a drag to cancel.
    func cancelDrag() -> Bool {
        guard anchor != nil else { return false }
        anchor = nil
        pointer = nil
        ignoresDragUntilMouseUp = true
        refresh()
        return true
    }

    private var liveSelection: GridSelection? {
        guard let pointer else { return nil }
        return GridSelection(grid.cell(at: anchor ?? pointer, in: bounds.size), grid.cell(at: pointer, in: bounds.size))
    }

    private func refresh() {
        needsDisplay = true
        onPreview(liveSelection)
    }

    private func track(_ event: NSEvent) {
        pointer = convert(event.locationInWindow, from: nil)
        refresh()
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }

    override func mouseMoved(with event: NSEvent) {
        if anchor == nil, !ignoresDragUntilMouseUp { track(event) }
    }

    override func mouseExited(with event: NSEvent) {
        guard anchor == nil else { return }
        pointer = nil
        refresh()
    }

    override func mouseDown(with event: NSEvent) {
        ignoresDragUntilMouseUp = false
        anchor = convert(event.locationInWindow, from: nil)
        track(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if anchor != nil { track(event) }
    }

    override func mouseUp(with event: NSEvent) {
        ignoresDragUntilMouseUp = false
        guard anchor != nil else { return }
        track(event)
        // Commit before clearing the drag, or the preview shrinks to one cell while the window resizes.
        if let liveSelection { onCommit(liveSelection) }
        anchor = nil
        if !bounds.contains(convert(event.locationInWindow, from: nil)) { pointer = nil }
        refresh()
    }

    override func draw(_ dirtyRect: NSRect) {
        let selection = anchor == nil ? restingSelection ?? liveSelection : liveSelection
        let width = bounds.width / CGFloat(grid.columns)
        let height = bounds.height / CGFloat(grid.rows)
        let inset: CGFloat = min(width, height) > 16 ? 1.5 : 0.75
        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let cell = NSRect(x: CGFloat(column) * width, y: CGFloat(row) * height, width: width, height: height)
                    .insetBy(dx: inset, dy: inset)
                let selected = selection?.contains(row: row, column: column) == true
                (selected ? NSColor.controlAccentColor : NSColor.labelColor.withAlphaComponent(0.14)).setFill()
                NSBezierPath(roundedRect: cell, xRadius: 2.5, yRadius: 2.5).fill()
            }
        }
    }
}
