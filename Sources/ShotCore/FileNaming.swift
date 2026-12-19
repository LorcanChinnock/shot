import Foundation

public enum FileNaming {
    public static func baseName(for date: Date, prefix: String = Preferences.defaultFilePrefix) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "\(prefix) \(formatter.string(from: date))"
    }

    public static func endsWithTimestamp(_ fileName: String) -> Bool {
        fileName.contains(#/\d{4}-\d{2}-\d{2} at \d{2}\.\d{2}\.\d{2}(?: \([^)]*\))*(?:\.\w+)?$/#)
    }

    public static func uniqueURL(in folder: URL, date: Date, pathExtension: String, prefix: String = Preferences.defaultFilePrefix, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let base = baseName(for: date, prefix: prefix)
        var url = folder.appendingPathComponent("\(base).\(pathExtension)")
        var counter = 2
        while exists(url) {
            url = folder.appendingPathComponent("\(base) (\(counter)).\(pathExtension)")
            counter += 1
        }
        return url
    }

    public static func writeNew(_ data: Data, in folder: URL, name: () -> URL) throws -> URL {
        let temporary = folder.appendingPathComponent(".shot-\(UUID().uuidString).tmp")
        try data.write(to: temporary, options: [.atomic, .withoutOverwriting])
        defer { try? FileManager.default.removeItem(at: temporary) }
        for _ in 0 ..< 100 {
            let url = name()
            if renameExclusively(temporary, to: url) == 0 {
                return url
            }
            let failure = errno
            guard failure == EEXIST else {
                throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path, NSUnderlyingErrorKey: POSIXError(POSIXErrorCode(rawValue: failure) ?? .EIO)])
            }
        }
        throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: folder.path])
    }

    static func renameExclusively(_ source: URL, to target: URL) -> Int32 {
        renamex_np(source.path, target.path, UInt32(RENAME_EXCL))
    }

    public static func recoveredURL(in folder: URL, date: Date, part: Int? = nil, prefix: String = Preferences.defaultFilePrefix, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let base = baseName(for: date, prefix: prefix) + (part.map { " (recovered, part \($0))" } ?? " (recovered)")
        var url = folder.appendingPathComponent("\(base).mp4")
        var counter = 2
        while exists(url) {
            url = folder.appendingPathComponent("\(base) (\(counter)).mp4")
            counter += 1
        }
        return url
    }
}
