import Foundation
import os

private let log = Logger.shot("earlier-id")

public struct EarlierBundleID: Sendable {
    public static let movedKey = "movedFromEarlierBundleID"

    public let earlier: String
    public let current: String

    public init?(replacedBy current: String) {
        let base = "com.lorcanwashere.Shot"
        guard current == base || current.hasPrefix(base + ".") else {
            return nil
        }
        self.current = current
        earlier = "dev.lorcan.Shot" + current.dropFirst(base.count)
    }

    public func carryOver(in store: UserDefaults = .standard, applicationSupport: URL = .applicationSupportDirectory) {
        let settings = Self.settingsToCarry(from: store.persistentDomain(forName: earlier) ?? [:], into: store.persistentDomain(forName: current) ?? [:])
        for (key, value) in settings {
            store.set(value, forKey: key)
        }
        do {
            if try moveFiles(in: applicationSupport) {
                log.notice("Moved the files kept under \(earlier, privacy: .public)")
            }
        } catch {
            log.error("Couldn't move every file kept under \(earlier, privacy: .public): \(error.localizedDescription)")
        }
    }

    static func settingsToCarry(from earlier: [String: Any], into current: [String: Any]) -> [String: Any] {
        guard current[movedKey] == nil else {
            return [:]
        }
        var settings = earlier.filter { current[$0.key] == nil }
        settings[movedKey] = true
        return settings
    }

    @discardableResult
    func moveFiles(in applicationSupport: URL) throws -> Bool {
        let old = applicationSupport.appendingPathComponent(earlier, isDirectory: true)
        guard Self.isFolder(old) else {
            return false
        }
        try pointProjectsAtNewFolder(in: old.appendingPathComponent("Projects", isDirectory: true))
        try Self.merge(old, into: applicationSupport.appendingPathComponent(current, isDirectory: true))
        return true
    }

    private func pointProjectsAtNewFolder(in projects: URL) throws {
        guard Self.isFolder(projects) else {
            return
        }
        for file in try FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil) where file.pathExtension == "json" {
            let text = try String(contentsOf: file, encoding: .utf8)
            var moved = text
            for folder in ["/Application Support/", "/Application%20Support/"] {
                moved = moved.replacingOccurrences(of: folder + earlier + "/", with: folder + current + "/")
            }
            if moved != text {
                try Data(moved.utf8).write(to: file, options: .atomic)
            }
        }
    }

    private static func merge(_ old: URL, into new: URL) throws {
        guard FileManager.default.fileExists(atPath: new.path) else {
            try FileManager.default.moveItem(at: old, to: new)
            return
        }
        guard isFolder(old), isFolder(new) else {
            return
        }
        let items = try FileManager.default.contentsOfDirectory(at: old, includingPropertiesForKeys: nil).sorted { $0.lastPathComponent < $1.lastPathComponent }
        for item in items.filter({ !isFolder($0) }) + items.filter(isFolder) {
            try merge(item, into: new.appendingPathComponent(item.lastPathComponent))
        }
    }

    private static func isFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }
}
