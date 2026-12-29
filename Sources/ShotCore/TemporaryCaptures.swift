import Foundation

public enum TemporaryCaptures {
    public static var folder: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Shot") }

    public static let maxAge: TimeInterval = 24 * 60 * 60

    public static func isTemporary(_ file: URL, in folder: URL = folder) -> Bool {
        file.deletingLastPathComponent().resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path
    }

    public static func writeShared(_ png: Data, namedAfter capture: URL, in folder: URL = folder) throws -> URL {
        let own = sharedFolder(in: folder).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        let file = own.appendingPathComponent(capture.deletingPathExtension().lastPathComponent).appendingPathExtension("png")
        try png.write(to: file)
        return file
    }

    private static func sharedFolder(in folder: URL) -> URL { folder.appendingPathComponent("shared") }

    @discardableResult
    public static func sweep(_ folder: URL = folder, before cutoff: Date = Date().addingTimeInterval(-maxAge)) -> Int {
        delete(.isRegularFileKey, in: folder, before: cutoff) + delete(.isDirectoryKey, in: sharedFolder(in: folder), before: cutoff)
    }

    private static func delete(_ kind: URLResourceKey, in folder: URL, before cutoff: Date) -> Int {
        let keys: [URLResourceKey] = [kind, .contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        var swept = 0
        for file in files {
            guard let values = try? file.resourceValues(forKeys: Set(keys)), values.allValues[kind] as? Bool == true,
                  (values.contentModificationDate ?? .distantPast) < cutoff
            else {
                continue
            }
            if (try? FileManager.default.removeItem(at: file)) != nil {
                swept += 1
            }
        }
        return swept
    }
}
