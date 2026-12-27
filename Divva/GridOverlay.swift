import AppKit
import DivvaCore
import SwiftUI

/// Draws the grid over the whole display while its settings are open. Clicks pass through it.
final class GridOverlayWindow: NSWindow {
    init(store: PreferencesStore) {
        super.init(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        collectionBehavior = [.moveToActiveSpace, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        let view = NSHostingView(rootView: GridOverlay(store: store))
        view.sizingOptions = []
        contentView = view
    }

    /// Above other apps' windows, which are behind Divva while it is active, but below `window`.
    func show(behind window: NSWindow) {
        guard let screen = window.screen else { return orderOut(nil) }
        setFrame(screen.visibleFrame, display: true)
        order(.below, relativeTo: window.windowNumber)
    }
}

private struct GridOverlay: View {
    @ObservedObject var store: PreferencesStore
    private var preferences: Preferences { store.preferences }

    var body: some View {
        Canvas { context, size in
            for row in 0..<preferences.grid.rows {
                for column in 0..<preferences.grid.columns {
                    let cell = GridCell(row: row, column: column)
                    let outline = Path(roundedRect: rect(GridSelection(cell, cell), in: size).insetBy(dx: 2, dy: 2), cornerRadius: 6)
                    if preferences.showPreview {
                        context.fill(outline, with: .color(.accentColor.opacity(preferences.previewOpacity)))
                    }
                    // Dark under light, so the lines show on any background.
                    context.stroke(outline, with: .color(.black.opacity(0.4)), lineWidth: 3)
                    context.stroke(outline, with: .color(.white.opacity(0.85)), lineWidth: 1)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Uses the real layout code, flipped because a canvas starts at the top left.
    private func rect(_ selection: GridSelection, in size: CGSize) -> CGRect {
        let frame = Layout.frame(for: selection, in: preferences.grid, visibleFrame: CGRect(origin: .zero, size: size),
                                 margins: preferences.activeMargins)
        return ScreenGeometry.flip(frame, primaryHeight: size.height)
    }
}
