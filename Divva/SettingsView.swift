import Combine
import DivvaCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PreferencesStore
    @ObservedObject var hotKeys: HotKeyCenter

    var body: some View {
        TabView {
            GeneralSettings(store: store, hotKeys: hotKeys).tabItem { Label("General", systemImage: "gearshape") }
            GridSettings(store: store).tabItem { Label("Grid", systemImage: "square.grid.3x3") }
            RegionSettings(store: store, hotKeys: hotKeys).tabItem { Label("Regions", systemImage: "keyboard") }
        }
        .padding()
        .frame(width: 520, height: 500)
    }
}

private struct GeneralSettings: View {
    @ObservedObject var store: PreferencesStore
    @ObservedObject var hotKeys: HotKeyCenter
    @State private var isTrusted = Accessibility.isTrusted
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var hotkeyProblem: ShortcutProblem?
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Permission") {
                LabeledContent {
                    if isTrusted {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open System Settings…", action: Accessibility.openSystemSettings)
                    }
                } label: {
                    Text("Accessibility")
                    if !isTrusted { Text("Divva needs this to move and resize windows.") }
                }
            }
            Section {
                LabeledContent {
                    ShortcutRecorder(combo: store.preferences.hotkey, hotKeys: hotKeys, onChange: setHotkey)
                } label: {
                    Text("Show grid")
                    if let hotkeyProblem {
                        Text(hotkeyProblem.message).foregroundStyle(.red)
                    } else if let combo = store.preferences.hotkey, hotKeys.rejected.contains(combo) {
                        Text("macOS refused this shortcut. Another app may be using it.").foregroundStyle(.red)
                    }
                }
                Toggle("Keep grid open after resizing", isOn: $store.preferences.keepPanelOpen)
                Toggle("Repeat a region's shortcut to move to the next display", isOn: $store.preferences.cycleScreens)
            }
            Section {
                Toggle(isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin)) {
                    Text("Open at login")
                    if let loginError { Text(loginError).foregroundStyle(.red) }
                }
                Toggle(isOn: $store.preferences.showMenuBarIcon) {
                    Text("Show menu bar icon")
                    if !store.preferences.showMenuBarIcon { Text("Open Divva again to get back to these settings.") }
                }
            }
            HStack {
                Spacer()
                Button("Quit Divva") { NSApp.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .onReceive(refresh) { _ in
            isTrusted = Accessibility.isTrusted
            opensAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func setHotkey(_ combo: KeyCombo?) {
        hotkeyProblem = combo.flatMap(store.preferences.problem(withHotkey:))
        if hotkeyProblem == nil { store.preferences.hotkey = combo }
    }

    private func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = SMAppService.mainApp.status == .requiresApproval
                ? "Allow Divva under Login Items in System Settings." : nil
        } catch {
            loginError = error.localizedDescription
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct GridSettings: View {
    @ObservedObject var store: PreferencesStore

    var body: some View {
        Form {
            Section("Grid") {
                Stepper("Rows: \(store.preferences.defaultGrid.rows)", value: rows, in: GridSize.range)
                Stepper("Columns: \(store.preferences.defaultGrid.columns)", value: columns, in: GridSize.range)
                Toggle(isOn: $store.preferences.resetGridOnOpen) {
                    Text("Always open with this size")
                    Text("When off, the grid keeps the size you last used.")
                }
                Toggle("Preview the new window position", isOn: $store.preferences.showPreview)
            }
            Section("Margins") {
                Toggle("Use margins", isOn: $store.preferences.marginsEnabled)
                Group {
                    field("Left edge", \.left)
                    field("Right edge", \.right)
                    field("Top edge", \.top)
                    field("Bottom edge", \.bottom)
                    field("Between windows, horizontal", \.horizontalGap)
                    field("Between windows, vertical", \.verticalGap)
                }
                .disabled(!store.preferences.marginsEnabled)
            }
        }
        .formStyle(.grouped)
    }

    private var rows: Binding<Int> {
        Binding(get: { store.preferences.defaultGrid.rows },
                set: { store.preferences.defaultGrid = GridSize(rows: $0, columns: store.preferences.defaultGrid.columns) })
    }

    private var columns: Binding<Int> {
        Binding(get: { store.preferences.defaultGrid.columns },
                set: { store.preferences.defaultGrid = GridSize(rows: store.preferences.defaultGrid.rows, columns: $0) })
    }

    private func field(_ title: String, _ path: WritableKeyPath<Margins, Double>) -> some View {
        let value = Binding(
            get: { store.preferences.margins[keyPath: path] },
            set: { store.preferences.margins[keyPath: path] = min(max($0, Margins.range.lowerBound), Margins.range.upperBound) })
        return LabeledContent(title) {
            TextField(title, value: value, format: .number.precision(.fractionLength(0)))
                .labelsHidden().multilineTextAlignment(.trailing).frame(width: 60)
            Stepper(title, value: value, in: Margins.range).labelsHidden()
        }
    }
}
