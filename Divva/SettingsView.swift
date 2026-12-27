import Combine
import DivvaCore
import ServiceManagement
import SwiftUI

struct GeneralSettings: View {
    @ObservedObject var store: PreferencesStore
    @ObservedObject var hotKeys: HotKeyCenter
    @State private var isTrusted = Accessibility.isTrusted
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var hotkeyProblem: ShortcutProblem?
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Options") {
                    Toggle(isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin)) {
                        Text("Start Divva at login")
                        if let loginError { Text(loginError).foregroundStyle(.red) }
                    }
                    Toggle(isOn: $store.preferences.showMenuBarIcon) {
                        Text("Show menu bar icon")
                        if !store.preferences.showMenuBarIcon { Text("Open Divva again to get back to these settings.") }
                    }
                    Toggle("Keep grid open until dismissed", isOn: $store.preferences.keepPanelOpen)
                    LabeledContent {
                        ShortcutRecorder(combo: store.preferences.hotkey, hotKeys: hotKeys, onChange: setHotkey)
                    } label: {
                        Text("Use global shortcut")
                        if let hotkeyProblem {
                            Text(hotkeyProblem.message).foregroundStyle(.red)
                        } else if let combo = store.preferences.hotkey, hotKeys.rejected.contains(combo) {
                            Text("macOS refused this shortcut. Another app may be using it.").foregroundStyle(.red)
                        }
                    }
                }
                Section("Permissions check") {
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
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Quit Divva") { NSApp.terminate(nil) }
            }
            .padding([.horizontal, .bottom], 20)
        }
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

struct GridSettings: View {
    @ObservedObject var store: PreferencesStore

    var body: some View {
        Form {
            Section("Grid") {
                Stepper("Rows: \(store.preferences.grid.rows)", value: rows, in: GridSize.range).controlSize(.small)
                Stepper("Columns: \(store.preferences.grid.columns)", value: columns, in: GridSize.range).controlSize(.small)
                Toggle("Preview window", isOn: $store.preferences.showPreview)
                if store.preferences.showPreview {
                    LabeledContent("Preview opacity") {
                        Slider(value: $store.preferences.previewOpacity, in: Preferences.previewOpacityRange).frame(width: 180)
                        Text(store.preferences.previewOpacity, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit().frame(width: 44, alignment: .trailing)
                    }
                }
                Toggle(isOn: $store.preferences.fixedGrid) {
                    Text("Use fixed grid size")
                    Text("When off, ⌘+, ⌘- and ⌥ change the size while the grid is open.")
                }
            }
            Section("Margins") {
                Toggle("Use margins", isOn: $store.preferences.marginsEnabled)
                if store.preferences.marginsEnabled {
                    field("Left", \.left)
                    field("Right", \.right)
                    field("Top", \.top)
                    field("Bottom", \.bottom)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var rows: Binding<Int> {
        Binding(get: { store.preferences.grid.rows },
                set: { store.preferences.grid = GridSize(rows: $0, columns: store.preferences.grid.columns) })
    }

    private var columns: Binding<Int> {
        Binding(get: { store.preferences.grid.columns },
                set: { store.preferences.grid = GridSize(rows: store.preferences.grid.rows, columns: $0) })
    }

    private func field(_ title: String, _ path: WritableKeyPath<Margins, Double>) -> some View {
        let value = Binding(
            get: { store.preferences.margins[keyPath: path] },
            set: { store.preferences.margins[keyPath: path] = min(max($0, Margins.range.lowerBound), Margins.range.upperBound) })
        return LabeledContent(title) {
            TextField(title, value: value, format: .number.precision(.fractionLength(0)))
                .labelsHidden().multilineTextAlignment(.trailing).frame(width: 60)
            Stepper(title, value: value, in: Margins.range).labelsHidden().controlSize(.small)
        }
    }
}
