import CoreGraphics
import Foundation

public enum ShotAction: String, CaseIterable, Sendable {
    case screenshot
    case record
    case pickColor = "pick-color"
    case copyPath = "copy-path"

    public var isRecording: Bool { self == .record }

    public var hasShortcut: Bool {
        switch self {
        case .pickColor, .copyPath: false
        case .screenshot, .record: true
        }
    }

    public var defaultCombo: KeyCombo? {
        switch self {
        case .screenshot: KeyCombo(key: .four, modifiers: KeyCombo.control | KeyCombo.shift)
        case .record: KeyCombo(key: .five, modifiers: KeyCombo.control | KeyCombo.shift)
        case .pickColor, .copyPath: nil
        }
    }

    public func defaultCombo(replacingSystemScreenshots: Bool) -> KeyCombo? {
        guard replacingSystemScreenshots else {
            return defaultCombo
        }
        switch self {
        case .screenshot: return KeyCombo(key: .four, modifiers: KeyCombo.command | KeyCombo.shift)
        case .record: return KeyCombo(key: .five, modifiers: KeyCombo.command | KeyCombo.shift)
        case .pickColor, .copyPath: return defaultCombo
        }
    }

    public enum Conflict: Equatable, Sendable {
        case reserved
        case taken(by: ShotAction)
    }

    public static let reservedCombos = Set([KeyCode.q, .w, .tab, .space, .h, .m].map { KeyCombo(key: $0, modifiers: KeyCombo.command) })

    public func conflict(for combo: KeyCombo, bindings: [ShotAction: KeyCombo]) -> Conflict? {
        if Self.reservedCombos.contains(combo) {
            return .reserved
        }
        return Self.allCases.first { $0 != self && bindings[$0] == combo }.map { .taken(by: $0) }
    }
}

public struct KeyCombo: Equatable, Hashable, Sendable {
    public static let command: UInt32 = 1 << 8
    public static let shift: UInt32 = 1 << 9
    public static let option: UInt32 = 1 << 11
    public static let control: UInt32 = 1 << 12

    public var keyCode: UInt32
    public var modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public init(key: KeyCode, modifiers: UInt32) {
        self.init(keyCode: UInt32(key.rawValue), modifiers: modifiers)
    }

    public var key: KeyCode? { KeyCode(keyCode) }

    public var encoded: String { "\(keyCode):\(modifiers)" }

    public init?(encoded: String) {
        let parts = encoded.split(separator: ":")
        guard parts.count == 2, let code = UInt32(parts[0]), let mods = UInt32(parts[1]) else {
            return nil
        }
        self.init(keyCode: code, modifiers: mods)
    }

    public var keyLabel: String { key?.label ?? "#\(keyCode)" }

    public init(keyCode: UInt32, eventFlags flags: CGEventFlags) {
        var modifiers: UInt32 = 0
        if flags.contains(.maskCommand) { modifiers |= Self.command }
        if flags.contains(.maskShift) { modifiers |= Self.shift }
        if flags.contains(.maskAlternate) { modifiers |= Self.option }
        if flags.contains(.maskControl) { modifiers |= Self.control }
        self.init(keyCode: keyCode, modifiers: modifiers)
    }

    public var eventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if modifiers & Self.command != 0 { flags.insert(.maskCommand) }
        if modifiers & Self.shift != 0 { flags.insert(.maskShift) }
        if modifiers & Self.option != 0 { flags.insert(.maskAlternate) }
        if modifiers & Self.control != 0 { flags.insert(.maskControl) }
        return flags
    }

    public var displayString: String {
        var result = ""
        if modifiers & Self.control != 0 { result += "⌃" }
        if modifiers & Self.option != 0 { result += "⌥" }
        if modifiers & Self.shift != 0 { result += "⇧" }
        if modifiers & Self.command != 0 { result += "⌘" }
        return result + keyLabel
    }
}

extension ShotAction {
    public var title: String {
        switch self {
        case .screenshot: String(localized: "Screenshot")
        case .record: String(localized: "Record")
        case .pickColor: String(localized: "Pick Colour")
        case .copyPath: String(localized: "Copy Latest Capture's Path")
        }
    }
}

extension ShotAction.Conflict {
    public func message(for combo: KeyCombo) -> String {
        switch self {
        case .reserved: String(localized: "\(combo.displayString) is reserved by macOS")
        case let .taken(action): String(localized: "\(combo.displayString) is already used by \(action.title)")
        }
    }
}
