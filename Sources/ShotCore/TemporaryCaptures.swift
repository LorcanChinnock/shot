import Foundation

public enum TemporaryCaptures {
    public static var folder: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Shot") }

    public static let maxAge: TimeInterval = 24 * 60 * 60

    public static func isTemporary(_ file: URL, in folder: URL = folder) -> Bool {
        file.deletingLastPathComponent().resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path
    }

    @discardableResult
    public static func sweep(_ folder: URL = folder, before cutoff: Date = Date().addingTimeInterval(-maxAge)) -> Int {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        var swept = 0
        for file in files {
            guard let values = try? file.resourceValues(forKeys: Set(keys)), values.isRegularFile == true,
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
