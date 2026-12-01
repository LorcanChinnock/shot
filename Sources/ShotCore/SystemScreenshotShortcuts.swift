import Foundation

public enum SystemScreenshotShortcut: Int, CaseIterable, Sendable {
    case saveArea = 30
    case options = 184

    static let textCaptureID = "181"
    static let fullScreenID = "28"

    public static let domain = "com.apple.symbolichotkeys"
    public static let key = "AppleSymbolicHotKeys"

    var defaultKey: SymbolicHotKey {
        switch self {
        case .saveArea: SymbolicHotKey(character: "4", key: .four, modifiers: SymbolicHotKey.command | SymbolicHotKey.shift)
        case .options: SymbolicHotKey(character: "5", key: .five, modifiers: SymbolicHotKey.command | SymbolicHotKey.shift)
        }
    }

    public func isEnabled(in hotkeys: [String: Any]) -> Bool {
        guard let entry = hotkeys[String(rawValue)] as? [String: Any] else {
            return true
        }
        return entry["enabled"] as? Bool ?? true
    }

    public static func anyEnabled(in hotkeys: [String: Any]) -> Bool {
        allCases.contains { $0.isEnabled(in: hotkeys) }
    }

    public static func setting(enabled: Bool, in hotkeys: [String: Any]) -> [String: Any] {
        var result = hotkeys
        for shortcut in allCases {
            let id = String(shortcut.rawValue)
            var entry = hotkeys[id] as? [String: Any] ?? [:]
            if entry["value"] == nil {
                entry["value"] = ["parameters": shortcut.defaultKey.parameters, "type": "standard"] as [String: Any]
            }
            entry["enabled"] = enabled
            result[id] = entry
        }
        return result
    }

    public static func givingBackTextCaptureKey(in hotkeys: [String: Any]) -> [String: Any]? {
        givingBack(textCaptureID, in: hotkeys)
    }

    public static func givingBackFullScreenKey(in hotkeys: [String: Any]) -> [String: Any]? {
        givingBack(fullScreenID, in: hotkeys)
    }

    private static func givingBack(_ id: String, in hotkeys: [String: Any]) -> [String: Any]? {
        guard var entry = hotkeys[id] as? [String: Any], entry["enabled"] as? Bool == false else {
            return nil
        }
        entry["enabled"] = true
        var result = hotkeys
        result[id] = entry
        return result
    }
}

struct SymbolicHotKey: Equatable, Sendable {
    static let shift = 1 << 17
    static let command = 1 << 20

    let character: Unicode.Scalar
    let key: KeyCode
    let modifiers: Int

    var parameters: [Int] { [Int(character.value), Int(key.rawValue), modifiers] }
}
