import CoreGraphics

public struct GridCell: Equatable, Sendable {
    public var row: Int
    public var column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }
}

public struct GridSize: Codable, Equatable, Sendable {
    public static let range = 1...10

    public let rows: Int
    public let columns: Int

    public init(rows: Int, columns: Int) {
        self.rows = rows.clamped(to: Self.range)
        self.columns = columns.clamped(to: Self.range)
    }

    private init(uncheckedRows: Int, columns: Int) {
        rows = uncheckedRows
        self.columns = columns
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // Up to 20 because saved regions may use a subdivided grid.
        let range = Self.range.lowerBound...(Self.range.upperBound * 2)
        rows = try values.decode(Int.self, forKey: .rows).clamped(to: range)
        columns = try values.decode(Int.self, forKey: .columns).clamped(to: range)
    }

    /// Twice as many rows and columns, which may exceed `range`.
    public var subdivided: GridSize {
        GridSize(uncheckedRows: rows * 2, columns: columns * 2)
    }

    /// The cell under `point`, where the origin is the top-left corner. Points outside snap to the edge.
    public func cell(at point: CGPoint, in size: CGSize) -> GridCell {
        guard size.width > 0, size.height > 0 else { return GridCell(row: 0, column: 0) }
        return GridCell(
            row: Int((point.y / size.height * CGFloat(rows)).rounded(.down)).clamped(to: 0...(rows - 1)),
            column: Int((point.x / size.width * CGFloat(columns)).rounded(.down)).clamped(to: 0...(columns - 1))
        )
    }
}

/// An inclusive block of cells. Row 0 is the top row.
public struct GridSelection: Codable, Equatable, Sendable {
    public let top: Int
    public let left: Int
    public let bottom: Int
    public let right: Int

    public init(_ a: GridCell, _ b: GridCell) {
        top = min(a.row, b.row)
        bottom = max(a.row, b.row)
        left = min(a.column, b.column)
        right = max(a.column, b.column)
    }

    /// Goes through `init(_:_:)`, because saved edges in the wrong order would crash `contains`.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            GridCell(row: try values.decode(Int.self, forKey: .top), column: try values.decode(Int.self, forKey: .left)),
            GridCell(row: try values.decode(Int.self, forKey: .bottom), column: try values.decode(Int.self, forKey: .right))
        )
    }

    public func contains(row: Int, column: Int) -> Bool {
        (top...bottom).contains(row) && (left...right).contains(column)
    }

    public func clamped(to grid: GridSize) -> GridSelection {
        GridSelection(
            GridCell(row: top.clamped(to: 0...(grid.rows - 1)), column: left.clamped(to: 0...(grid.columns - 1))),
            GridCell(row: bottom.clamped(to: 0...(grid.rows - 1)), column: right.clamped(to: 0...(grid.columns - 1)))
        )
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
