import Foundation

/// Raw values match Carbon's modifier masks, which `RegisterEventHotKey` expects.
public struct KeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let command = KeyModifiers(rawValue: 1 << 8)
    public static let shift = KeyModifiers(rawValue: 1 << 9)
    public static let option = KeyModifiers(rawValue: 1 << 11)
    public static let control = KeyModifiers(rawValue: 1 << 12)
}

public struct KeyCombo: Codable, Hashable, Sendable {
    public static let escapeKeyCode: UInt32 = 53
    /// F1 to F20 in Carbon's virtual key codes. These work globally without a modifier.
    public static let functionKeyCodes: Set<UInt32> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
    ]

    public var keyCode: UInt32
    public var modifiers: KeyModifiers

    public init(keyCode: UInt32, modifiers: KeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// Real key codes fit in 16 bits.
    var isValid: Bool { keyCode <= UInt32(UInt16.max) }

    /// Shift alone is not enough, because the shortcut would swallow ordinary typing everywhere.
    public var canBeGlobal: Bool {
        !modifiers.isDisjoint(with: [.command, .option, .control]) || Self.functionKeyCodes.contains(keyCode)
    }
}

public struct Preset: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var combo: KeyCombo?
    public var isGlobal: Bool
    public var grid: GridSize
    public var selection: GridSelection

    public init(id: UUID = UUID(), name: String, combo: KeyCombo?, isGlobal: Bool,
                grid: GridSize, selection: GridSelection) {
        self.id = id
        self.name = name
        self.combo = combo
        self.isGlobal = isGlobal
        self.grid = grid
        self.selection = selection
    }
}

public enum ShortcutProblem: Equatable, Sendable {
    case needsModifier
    case reserved
    case usedByGridHotkey
    case usedByPreset(String)
}

public struct Preferences: Codable, Equatable, Sendable {
    /// ⌘⇧Space.
    public var hotkey: KeyCombo? = KeyCombo(keyCode: 49, modifiers: [.command, .shift])
    public var showMenuBarIcon = true
    public var keepPanelOpen = false
    public static let previewOpacityRange = 0.1...1.0

    public var showPreview = true
    public var previewOpacity = 0.25
    public var marginsEnabled = false
    public var margins = Margins()
    public var grid = GridSize(rows: 10, columns: 8)
    /// Stops the grid from being changed with the keyboard while it is open.
    public var fixedGrid = false
    public var presets: [Preset] = []

    public init() {}

    // Missing keys keep their defaults, so settings survive new versions adding fields.
    public init(from decoder: Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        // A stored null means the user cleared the hotkey, which differs from a missing key.
        if values.contains(.hotkey) {
            hotkey = try values.decodeIfPresent(KeyCombo.self, forKey: .hotkey)
        }
        showMenuBarIcon = try values.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? showMenuBarIcon
        keepPanelOpen = try values.decodeIfPresent(Bool.self, forKey: .keepPanelOpen) ?? keepPanelOpen
        showPreview = try values.decodeIfPresent(Bool.self, forKey: .showPreview) ?? showPreview
        previewOpacity = (try values.decodeIfPresent(Double.self, forKey: .previewOpacity) ?? previewOpacity)
            .clamped(to: Self.previewOpacityRange)
        marginsEnabled = try values.decodeIfPresent(Bool.self, forKey: .marginsEnabled) ?? marginsEnabled
        margins = try values.decodeIfPresent(Margins.self, forKey: .margins) ?? margins
        grid = try values.decodeIfPresent(GridSize.self, forKey: .grid) ?? grid
        fixedGrid = try values.decodeIfPresent(Bool.self, forKey: .fixedGrid) ?? fixedGrid
        presets = try values.decodeIfPresent([Preset].self, forKey: .presets) ?? presets
        dropUnsafeShortcuts()
    }

    /// The settings file can be edited outside Divva, which skips the checks in the settings window.
    private mutating func dropUnsafeShortcuts() {
        if let combo = hotkey, !combo.isValid || !combo.canBeGlobal { hotkey = nil }
        for index in presets.indices {
            guard let combo = presets[index].combo else { continue }
            if !combo.isValid { presets[index].combo = nil }
            if !combo.canBeGlobal { presets[index].isGlobal = false }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        // Not encodeIfPresent: a cleared hotkey must be written as null.
        try values.encode(hotkey, forKey: .hotkey)
        try values.encode(showMenuBarIcon, forKey: .showMenuBarIcon)
        try values.encode(keepPanelOpen, forKey: .keepPanelOpen)
        try values.encode(showPreview, forKey: .showPreview)
        try values.encode(previewOpacity, forKey: .previewOpacity)
        try values.encode(marginsEnabled, forKey: .marginsEnabled)
        try values.encode(margins, forKey: .margins)
        try values.encode(grid, forKey: .grid)
        try values.encode(fixedGrid, forKey: .fixedGrid)
        try values.encode(presets, forKey: .presets)
    }

    enum CodingKeys: String, CodingKey {
        case hotkey, showMenuBarIcon, keepPanelOpen, showPreview, previewOpacity, marginsEnabled
        case margins, grid, fixedGrid, presets
    }

    public var activeMargins: Margins { marginsEnabled ? margins : .none }

    public func problem(withHotkey combo: KeyCombo) -> ShortcutProblem? {
        if combo.keyCode == KeyCombo.escapeKeyCode { return .reserved }
        if !combo.canBeGlobal { return .needsModifier }
        return presets.first { $0.combo == combo }.map { .usedByPreset($0.name) }
    }

    public func problem(with preset: Preset) -> ShortcutProblem? {
        guard let combo = preset.combo else { return nil }
        if combo.keyCode == KeyCombo.escapeKeyCode { return .reserved }
        if preset.isGlobal && !combo.canBeGlobal { return .needsModifier }
        if combo == hotkey { return .usedByGridHotkey }
        return presets.first { $0.id != preset.id && $0.combo == combo }.map { .usedByPreset($0.name) }
    }
}
