import Foundation

extension Gallery {
    public static func folderPath(_ folder: URL, home: URL, displayName: (String) -> String = { ($0 as NSString).lastPathComponent }) -> String {
        let folderPath = folder.standardizedFileURL.path
        let homePath = home.standardizedFileURL.path
        guard folderPath != homePath else {
            return displayName(folderPath)
        }
        let prefix = homePath.hasSuffix("/") ? homePath : homePath + "/"
        guard folderPath.hasPrefix(prefix) else {
            return folderPath
        }
        var path = homePath
        var names: [String] = []
        for component in folderPath.dropFirst(prefix.count).split(separator: "/") {
            path += "/" + component
            names.append(displayName(path))
        }
        return names.joined(separator: "/")
    }

    public static func trashFan(count: Int) -> [Double] {
        switch count {
        case ..<1: []
        case 1: [-3]
        case 2: [-6, 5]
        default: [-8, 0, 7]
        }
    }
}

extension KeyCombo {
    public var keycaps: [String] {
        var keys: [String] = []
        if modifiers & Self.control != 0 { keys.append("⌃") }
        if modifiers & Self.option != 0 { keys.append("⌥") }
        if modifiers & Self.shift != 0 { keys.append("⇧") }
        if modifiers & Self.command != 0 { keys.append("⌘") }
        return keys + [keyLabel]
    }
}
