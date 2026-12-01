import Foundation

public enum VoiceoverTakes {
    public static let grace: TimeInterval = 24 * 60 * 60

    public static func folder(bundleID: String) -> URL {
        AppSupport.folder(bundleID: bundleID).appendingPathComponent("Voiceovers", isDirectory: true)
    }

    public static func newFile(in folder: URL) -> URL {
        folder.appendingPathComponent("Voiceover \(UUID().uuidString).m4a")
    }

    public static func unused(_ takes: [(file: URL, modified: Date)], projects: [String], now: Date) -> [URL] {
        takes.filter { take in
            guard now.timeIntervalSince(take.modified) > grace, let id = takeID(of: take.file) else {
                return false
            }
            return !projects.contains { $0.contains(id) }
        }.map(\.file)
    }

    @discardableResult
    public static func removeUnused(in folder: URL, projects: ProjectStore, now: Date = Date()) -> Int {
        guard let stored = projects.storedTexts() else {
            return 0
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let takes = files.compactMap { file -> (file: URL, modified: Date)? in
            guard let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else {
                return nil
            }
            return (file, modified)
        }
        let unused = unused(takes, projects: stored, now: now)
        for file in unused {
            try? FileManager.default.removeItem(at: file)
        }
        return unused.count
    }

    private static func takeID(of file: URL) -> String? {
        let name = file.deletingPathExtension().lastPathComponent
        guard file.pathExtension == "m4a", name.hasPrefix("Voiceover ") else {
            return nil
        }
        let id = String(name.dropFirst("Voiceover ".count))
        return UUID(uuidString: id) == nil ? nil : id
    }
}
