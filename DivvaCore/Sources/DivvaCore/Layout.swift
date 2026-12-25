import CoreGraphics

public struct Margins: Codable, Equatable, Sendable {
    public static let range: ClosedRange<Double> = 0...300
    public static let none = Margins(left: 0, right: 0, top: 0, bottom: 0, horizontalGap: 0, verticalGap: 0)

    public var left: Double
    public var right: Double
    public var top: Double
    public var bottom: Double
    public var horizontalGap: Double
    public var verticalGap: Double

    public init(left: Double = 10, right: Double = 10, top: Double = 10, bottom: Double = 10,
                horizontalGap: Double = 10, verticalGap: Double = 10) {
        self.left = left
        self.right = right
        self.top = top
        self.bottom = bottom
        self.horizontalGap = horizontalGap
        self.verticalGap = verticalGap
    }
}

public enum Layout {
    /// The window frame for a selection, in AppKit coordinates (origin bottom-left, y up).
    public static func frame(for selection: GridSelection, in grid: GridSize,
                             visibleFrame: CGRect, margins: Margins) -> CGRect {
        let selection = selection.clamped(to: grid)
        let x = span(from: selection.left, through: selection.right, count: grid.columns,
                     length: visibleFrame.width, leading: margins.left, trailing: margins.right,
                     gap: margins.horizontalGap)
        let y = span(from: selection.top, through: selection.bottom, count: grid.rows,
                     length: visibleFrame.height, leading: margins.top, trailing: margins.bottom,
                     gap: margins.verticalGap)
        // Round edges, not sizes, so neighbouring windows meet exactly.
        let left = (visibleFrame.minX + x.start).rounded()
        let right = (visibleFrame.minX + x.end).rounded()
        let top = (visibleFrame.maxY - y.start).rounded()
        let bottom = (visibleFrame.maxY - y.end).rounded()
        return CGRect(x: left, y: bottom, width: right - left, height: top - bottom)
    }

    private static func span(from first: Int, through last: Int, count: Int, length: CGFloat,
                             leading: CGFloat, trailing: CGFloat, gap: CGFloat) -> (start: CGFloat, end: CGFloat) {
        // Large margins on small displays would otherwise leave cells with no size.
        let leading = min(max(leading, 0), length / 4)
        let trailing = min(max(trailing, 0), length / 4)
        let usable = length - leading - trailing
        let gap = min(max(gap, 0), usable / CGFloat(2 * count))
        let cell = (usable - gap * CGFloat(count - 1)) / CGFloat(count)
        let step = cell + gap
        return (leading + CGFloat(first) * step, leading + CGFloat(last) * step + cell)
    }
}

public enum ScreenGeometry {
    /// Converts between AppKit (bottom-left origin) and Accessibility (top-left origin) coordinates.
    /// Both are anchored to the primary display, and the conversion is its own inverse.
    public static func flip(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The screen showing most of `rect`, or the nearest one when it is entirely off screen.
    public static func screenIndex(for rect: CGRect, in screens: [CGRect]) -> Int? {
        func overlap(_ screen: CGRect) -> CGFloat {
            let shared = screen.intersection(rect)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        func distance(_ screen: CGRect) -> CGFloat {
            hypot(screen.midX - rect.midX, screen.midY - rect.midY)
        }
        return screens.indices.max {
            let (a, b) = (overlap(screens[$0]), overlap(screens[$1]))
            return a == b ? distance(screens[$0]) > distance(screens[$1]) : a < b
        }
    }

    /// Centres a window that can't be resized in the selected area, on whole points.
    public static func center(_ size: CGSize, in area: CGRect) -> CGRect {
        CGRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(),
               width: size.width, height: size.height)
    }

    /// Moves `rect` the least distance needed to fit `bounds`. The top-left corner wins if it is too big.
    public static func nudge(_ rect: CGRect, into bounds: CGRect) -> CGRect {
        var result = rect
        result.origin.x = max(min(rect.minX, bounds.maxX - rect.width), bounds.minX)
        result.origin.y = min(max(rect.minY, bounds.minY), bounds.maxY - rect.height)
        return result
    }
}
