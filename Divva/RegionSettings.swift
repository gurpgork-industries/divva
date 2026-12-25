import DivvaCore
import SwiftUI

struct RegionSettings: View {
    @ObservedObject var store: PreferencesStore
    @ObservedObject var hotKeys: HotKeyCenter
    @State private var selected: Region.ID?
    @State private var editing: Region?

    var body: some View {
        VStack(alignment: .leading) {
            Text("Saved regions resize the current window with one shortcut.").foregroundStyle(.secondary)
            List(selection: $selected) {
                ForEach(store.preferences.regions) { region in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(region.name)
                            Text(region.isGlobal ? "Works everywhere" : "Works while the grid is open")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let combo = region.combo {
                            if region.isGlobal, hotKeys.rejected.contains(combo) {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                                    .help("macOS refused this shortcut. Another app may be using it.")
                            }
                            Text(combo.label).monospaced()
                        } else {
                            Text("No shortcut").foregroundStyle(.secondary)
                        }
                    }
                }
                .onMove { store.preferences.regions.move(fromOffsets: $0, toOffset: $1) }
            }
            .contextMenu(forSelectionType: Region.ID.self) { ids in
                Button("Edit…") { edit(ids.first) }
                Button("Delete", role: .destructive) { delete(ids.first) }
            } primaryAction: { edit($0.first) }
            .overlay {
                if store.preferences.regions.isEmpty { Text("No saved regions").foregroundStyle(.secondary) }
            }
            HStack {
                Button("New…") { editing = newRegion }.keyboardShortcut("n")
                Button("Edit…") { edit(selected) }.disabled(selected == nil)
                Button("Delete") { delete(selected) }.disabled(selected == nil).keyboardShortcut(.delete)
            }
        }
        .padding()
        .sheet(item: $editing) { region in
            RegionEditor(region: region, store: store, hotKeys: hotKeys)
        }
    }

    private var newRegion: Region {
        let grid = store.preferences.defaultGrid
        return Region(name: "", combo: nil, isGlobal: false, grid: grid,
                      selection: GridSelection(GridCell(row: 0, column: 0),
                                               GridCell(row: grid.rows - 1, column: (grid.columns - 1) / 2)))
    }

    private func edit(_ id: Region.ID?) {
        editing = store.preferences.regions.first { $0.id == id }
    }

    private func delete(_ id: Region.ID?) {
        store.preferences.regions.removeAll { $0.id == id }
        selected = nil
    }
}

private struct RegionEditor: View {
    @State var region: Region
    @ObservedObject var store: PreferencesStore
    let hotKeys: HotKeyCenter
    @Environment(\.dismiss) private var dismiss

    private var problem: ShortcutProblem? { store.preferences.problem(with: region) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Name", text: $region.name)
            HStack {
                ShortcutRecorder(combo: region.combo, hotKeys: hotKeys) { region.combo = $0 }
                Toggle("Works everywhere", isOn: $region.isGlobal)
            }
            if let problem { Text(problem.message).font(.callout).foregroundStyle(.red) }
            HStack {
                Stepper("Rows: \(region.grid.rows)", value: rows, in: limits(region.grid.rows))
                Spacer()
                Stepper("Columns: \(region.grid.columns)", value: columns, in: limits(region.grid.columns))
            }
            GridPicker(grid: region.grid, selection: $region.selection).frame(height: 220)
            Text("Drag to choose the region.").font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction).disabled(problem != nil)
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func limits(_ current: Int) -> ClosedRange<Int> {
        GridSize.range.lowerBound...max(GridSize.range.upperBound, current)
    }

    private var rows: Binding<Int> {
        Binding(get: { region.grid.rows }, set: { setGrid(GridSize(rows: $0, columns: region.grid.columns)) })
    }

    private var columns: Binding<Int> {
        Binding(get: { region.grid.columns }, set: { setGrid(GridSize(rows: region.grid.rows, columns: $0)) })
    }

    private func setGrid(_ grid: GridSize) {
        region.grid = grid
        region.selection = region.selection.clamped(to: grid)
    }

    private func save() {
        region.name = region.name.trimmingCharacters(in: .whitespaces)
        if region.name.isEmpty { region.name = "Untitled region" }
        if let index = store.preferences.regions.firstIndex(where: { $0.id == region.id }) {
            store.preferences.regions[index] = region
        } else {
            store.preferences.regions.append(region)
        }
        dismiss()
    }
}

private struct GridPicker: NSViewRepresentable {
    let grid: GridSize
    @Binding var selection: GridSelection

    func makeNSView(context: Context) -> GridView { GridView(grid: grid) }

    func updateNSView(_ view: GridView, context: Context) {
        view.grid = grid
        view.restingSelection = selection
        view.onCommit = { selection = $0 }
    }
}
