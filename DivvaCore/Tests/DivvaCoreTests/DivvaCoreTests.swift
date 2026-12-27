import CoreGraphics
import Foundation
import Testing
@testable import DivvaCore

private func select(_ top: Int, _ left: Int, _ bottom: Int, _ right: Int) -> GridSelection {
    GridSelection(GridCell(row: top, column: left), GridCell(row: bottom, column: right))
}

@Suite struct GridTests {
    @Test func clampsSizeButAllowsSubdivision() {
        #expect(GridSize(rows: 0, columns: 99) == GridSize(rows: 1, columns: 10))
        let subdivided = GridSize(rows: 10, columns: 10).subdivided
        #expect(subdivided.rows == 20 && subdivided.columns == 20)
    }

    @Test func subdividedGridSurvivesCoding() throws {
        let grid = GridSize(rows: 10, columns: 6).subdivided
        #expect(try JSONDecoder().decode(GridSize.self, from: JSONEncoder().encode(grid)) == grid)
    }

    @Test func findsCellsAndSnapsOutsidePoints() {
        let grid = GridSize(rows: 2, columns: 4)
        let size = CGSize(width: 400, height: 200)
        #expect(grid.cell(at: CGPoint(x: 0, y: 0), in: size) == GridCell(row: 0, column: 0))
        #expect(grid.cell(at: CGPoint(x: 100, y: 100), in: size) == GridCell(row: 1, column: 1))
        #expect(grid.cell(at: CGPoint(x: -50, y: 900), in: size) == GridCell(row: 1, column: 0))
        #expect(grid.cell(at: CGPoint(x: 400, y: 200), in: size) == GridCell(row: 1, column: 3))
    }

    @Test func selectionIgnoresDragDirection() {
        #expect(select(3, 4, 1, 2) == select(1, 2, 3, 4))
    }
}

@Suite struct LayoutTests {
    let screen = CGRect(x: 0, y: 80, width: 1200, height: 800)

    @Test func topRowIsAtTheTopOfTheScreen() {
        let frame = Layout.frame(for: select(0, 0, 0, 1), in: GridSize(rows: 2, columns: 4),
                                 visibleFrame: screen, margins: .none)
        #expect(frame == CGRect(x: 0, y: 480, width: 600, height: 400))
    }

    @Test func oneByOneFillsTheScreen() {
        let frame = Layout.frame(for: select(0, 0, 0, 0), in: GridSize(rows: 1, columns: 1),
                                 visibleFrame: screen, margins: .none)
        #expect(frame == screen)
    }

    @Test func marginsApplyOnlyAtScreenEdges() {
        let grid = GridSize(rows: 1, columns: 2)
        let left = Layout.frame(for: select(0, 0, 0, 0), in: grid, visibleFrame: screen, margins: Margins())
        let right = Layout.frame(for: select(0, 1, 0, 1), in: grid, visibleFrame: screen, margins: Margins())
        #expect(left.minX == 10 && right.maxX == 1190)
        #expect(right.minX == left.maxX)
        #expect(left.minY == 90 && left.maxY == 870)
    }

    @Test(arguments: 1...20) func neighboursMeetWithoutSeams(columns: Int) {
        let grid = columns <= 10 ? GridSize(rows: 1, columns: columns)
            : GridSize(rows: 1, columns: columns / 2).subdivided
        let odd = CGRect(x: -1367, y: 13, width: 1367, height: 751)
        let frames = (0..<grid.columns).map {
            Layout.frame(for: select(0, $0, 0, $0), in: grid, visibleFrame: odd, margins: .none)
        }
        for (a, b) in zip(frames, frames.dropFirst()) { #expect(a.maxX == b.minX) }
        #expect(frames.first?.minX == odd.minX && frames.last?.maxX == odd.maxX)
    }

    @Test func hugeMarginsStillLeaveUsableWindows() {
        let huge = Margins(left: 300, right: 300, top: 300, bottom: 300)
        let small = CGRect(x: 0, y: 0, width: 800, height: 600)
        let frame = Layout.frame(for: select(4, 4, 4, 4), in: GridSize(rows: 10, columns: 10),
                                 visibleFrame: small, margins: huge)
        #expect(frame.width > 0 && frame.height > 0 && small.contains(frame))
    }
}

@Suite struct ScreenGeometryTests {
    let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func flipsForDisplaysAboveBelowAndLeft() {
        let above = CGRect(x: 0, y: 900, width: 1000, height: 500)
        #expect(ScreenGeometry.flip(above, primaryHeight: 900) == CGRect(x: 0, y: -500, width: 1000, height: 500))
        let belowLeft = CGRect(x: -800, y: -600, width: 800, height: 600)
        #expect(ScreenGeometry.flip(belowLeft, primaryHeight: 900) == CGRect(x: -800, y: 900, width: 800, height: 600))
        #expect(ScreenGeometry.flip(ScreenGeometry.flip(above, primaryHeight: 900), primaryHeight: 900) == above)
    }

    @Test func picksScreenByOverlapThenDistance() {
        let screens = [primary, CGRect(x: -1000, y: 0, width: 1000, height: 900)]
        #expect(ScreenGeometry.screenIndex(for: CGRect(x: -300, y: 0, width: 400, height: 100), in: screens) == 1)
        #expect(ScreenGeometry.screenIndex(for: CGRect(x: 5000, y: 0, width: 100, height: 100), in: screens) == 0)
        #expect(ScreenGeometry.screenIndex(for: primary, in: []) == nil)
    }

    @Test func nudgesOversizedWindowsBackOnScreen() {
        let tooFarRight = CGRect(x: 1200, y: -50, width: 500, height: 300)
        #expect(ScreenGeometry.nudge(tooFarRight, into: primary) == CGRect(x: 940, y: 0, width: 500, height: 300))
        let tooBig = CGRect(x: 100, y: 0, width: 2000, height: 1000)
        let nudged = ScreenGeometry.nudge(tooBig, into: primary)
        #expect(nudged.minX == primary.minX && nudged.maxY == primary.maxY)
    }
}

@Suite struct PreferencesTests {
    private func preset(_ combo: KeyCombo?, global: Bool = false) -> Preset {
        Preset(name: "Left", combo: combo, isGlobal: global,
               grid: GridSize(rows: 1, columns: 2), selection: select(0, 0, 0, 0))
    }

    @Test func roundTripsIncludingClearedHotkey() throws {
        var preferences = Preferences()
        preferences.hotkey = nil
        preferences.presets = [preset(KeyCombo(keyCode: 0, modifiers: []))]
        let decoded = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(preferences))
        #expect(decoded == preferences)
    }

    @Test func missingFieldsKeepDefaults() throws {
        let decoded = try JSONDecoder().decode(Preferences.self, from: Data(#"{"keepPanelOpen":true}"#.utf8))
        #expect(decoded.keepPanelOpen)
        #expect(decoded.hotkey == Preferences().hotkey)
    }

    @Test func repairsUnsafeSavedShortcuts() throws {
        var preferences = Preferences()
        preferences.hotkey = KeyCombo(keyCode: 0, modifiers: [])
        preferences.presets = [
            preset(KeyCombo(keyCode: 0, modifiers: [.shift]), global: true),
            preset(KeyCombo(keyCode: 70_000, modifiers: [.command]), global: true),
        ]
        let decoded = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(preferences))
        #expect(decoded.hotkey == nil)
        #expect(decoded.presets[0].combo != nil && !decoded.presets[0].isGlobal)
        #expect(decoded.presets[1].combo == nil)
    }

    @Test func previewOpacityStaysVisible() throws {
        let decoded = try JSONDecoder().decode(Preferences.self, from: Data(#"{"previewOpacity":0}"#.utf8))
        #expect(decoded.previewOpacity == Preferences.previewOpacityRange.lowerBound)
    }

    @Test func reordersReversedSelection() throws {
        let json = Data(#"{"top":5,"left":4,"bottom":1,"right":2}"#.utf8)
        #expect(try JSONDecoder().decode(GridSelection.self, from: json) == select(1, 2, 5, 4))
    }

    @Test func reportsShortcutProblems() {
        var preferences = Preferences()
        let plain = KeyCombo(keyCode: 0, modifiers: [.shift])
        #expect(preferences.problem(with: preset(plain)) == nil)
        #expect(preferences.problem(with: preset(plain, global: true)) == .needsModifier)
        #expect(preferences.problem(with: preset(preferences.hotkey)) == .usedByGridHotkey)
        #expect(preferences.problem(with: preset(KeyCombo(keyCode: 53, modifiers: []))) == .reserved)

        let saved = preset(KeyCombo(keyCode: 0, modifiers: [.command]))
        preferences.presets = [saved]
        #expect(preferences.problem(with: saved) == nil)
        #expect(preferences.problem(with: preset(saved.combo)) == .usedByPreset("Left"))
        #expect(preferences.problem(withHotkey: saved.combo!) == .usedByPreset("Left"))
        #expect(KeyCombo(keyCode: 122, modifiers: []).canBeGlobal)
    }
}
