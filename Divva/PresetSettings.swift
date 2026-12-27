import DivvaCore
import SwiftUI

struct PresetSettings: View {
    @ObservedObject var store: PreferencesStore
    @ObservedObject var hotKeys: HotKeyCenter
    @State private var selected: Preset.ID?
    @State private var editing: Preset?
    @State private var globalProblem: ShortcutProblem?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Presets resize the current window with one shortcut. Double-click one to edit it.")
                .foregroundStyle(.secondary)
            Table(store.preferences.presets, selection: $selected) {
                TableColumn("Name", value: \.name)
                TableColumn("Shortcut") { shortcut(for: $0) }.width(130)
                TableColumn("Global") { preset in
                    Toggle("Global", isOn: isGlobal(preset)).labelsHidden().toggleStyle(.checkbox)
                        .disabled(preset.combo == nil)
                        .help(preset.combo == nil ? "Record a shortcut first" : "Works in any app, without opening the grid")
                }
                .width(50)
            }
            .tableStyle(.inset(alternatesRowBackgrounds: true))
            .contextMenu(forSelectionType: Preset.ID.self) { ids in
                Button("Edit…") { edit(ids.first) }
                Button("Delete", role: .destructive) { delete(ids.first) }
            } primaryAction: { edit($0.first) }
            .overlay {
                if store.preferences.presets.isEmpty { Text("No presets").foregroundStyle(.secondary) }
            }
            .clipShape(tableShape)
            .overlay { tableShape.strokeBorder(.separator) }
            HStack(spacing: 4) {
                Button { editing = newPreset } label: { Image(systemName: "plus").frame(width: 16, height: 16) }
                    .keyboardShortcut("n").help("Add a preset").accessibilityLabel("Add preset")
                Button { delete(selected) } label: { Image(systemName: "minus").frame(width: 16, height: 16) }
                    .keyboardShortcut(.delete).help("Delete the selected preset").accessibilityLabel("Delete preset")
                    .disabled(selected == nil)
                if let globalProblem {
                    Text(globalProblem.message).font(.callout).foregroundStyle(.red).padding(.leading, 8)
                }
            }
        }
        .padding(20)
        .sheet(item: $editing) { preset in
            PresetEditor(preset: preset, store: store, hotKeys: hotKeys)
        }
    }

    /// Matches the cards that grouped forms draw on the other tabs.
    private var tableShape: RoundedRectangle { RoundedRectangle(cornerRadius: 10, style: .continuous) }

    @ViewBuilder private func shortcut(for preset: Preset) -> some View {
        if let combo = preset.combo {
            HStack {
                Text(combo.label)
                if preset.isGlobal, hotKeys.rejected.contains(combo) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        .help("macOS refused this shortcut. Another app may be using it.")
                }
            }
        } else {
            Text("None").foregroundStyle(.secondary)
        }
    }

    /// Refuses shortcuts that can't be global, such as a single letter, and says why.
    private func isGlobal(_ preset: Preset) -> Binding<Bool> {
        Binding(get: { preset.isGlobal && preset.combo != nil }, set: { isOn in
            var changed = preset
            changed.isGlobal = isOn
            globalProblem = store.preferences.problem(with: changed)
            guard globalProblem == nil, let index = store.preferences.presets.firstIndex(where: { $0.id == preset.id }) else { return }
            store.preferences.presets[index] = changed
        })
    }

    private var newPreset: Preset {
        let grid = store.preferences.grid
        return Preset(name: "", combo: nil, isGlobal: false, grid: grid,
                      selection: GridSelection(GridCell(row: 0, column: 0),
                                               GridCell(row: grid.rows - 1, column: (grid.columns - 1) / 2)))
    }

    private func edit(_ id: Preset.ID?) {
        globalProblem = nil
        editing = store.preferences.presets.first { $0.id == id }
    }

    private func delete(_ id: Preset.ID?) {
        store.preferences.presets.removeAll { $0.id == id }
        selected = nil
        globalProblem = nil
    }
}

private struct PresetEditor: View {
    @State var preset: Preset
    @ObservedObject var store: PreferencesStore
    let hotKeys: HotKeyCenter
    @Environment(\.dismiss) private var dismiss

    private var problem: ShortcutProblem? { store.preferences.problem(with: preset) }
    private var wasGlobal: Bool { store.preferences.presets.first { $0.id == preset.id }?.isGlobal == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Name", text: $preset.name)
            ShortcutRecorder(combo: preset.combo, hotKeys: hotKeys) { combo in
                preset.combo = combo
                preset.isGlobal = wasGlobal && combo?.canBeGlobal == true
            }
            if let problem {
                Text(problem.message).font(.callout).foregroundStyle(.red)
            } else if wasGlobal, !preset.isGlobal {
                Text(preset.combo == nil ? "Saving turns off Global, because there is no shortcut."
                     : "Saving turns off Global, which needs ⌘, ⌥ or ⌃, or a function key.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Stepper("Rows: \(preset.grid.rows)", value: rows, in: limits(preset.grid.rows)).controlSize(.small)
                Spacer()
                Stepper("Columns: \(preset.grid.columns)", value: columns, in: limits(preset.grid.columns)).controlSize(.small)
            }
            GridPicker(grid: preset.grid, selection: $preset.selection).frame(height: 220)
            Text("Drag to choose the area.").font(.caption).foregroundStyle(.secondary)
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
        Binding(get: { preset.grid.rows }, set: { setGrid(GridSize(rows: $0, columns: preset.grid.columns)) })
    }

    private var columns: Binding<Int> {
        Binding(get: { preset.grid.columns }, set: { setGrid(GridSize(rows: preset.grid.rows, columns: $0)) })
    }

    private func setGrid(_ grid: GridSize) {
        preset.grid = grid
        preset.selection = preset.selection.clamped(to: grid)
    }

    private func save() {
        preset.name = preset.name.trimmingCharacters(in: .whitespaces)
        if preset.name.isEmpty { preset.name = "Untitled preset" }
        if let index = store.preferences.presets.firstIndex(where: { $0.id == preset.id }) {
            store.preferences.presets[index] = preset
        } else {
            store.preferences.presets.append(preset)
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
