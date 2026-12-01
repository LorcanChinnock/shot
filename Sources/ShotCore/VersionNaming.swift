import Foundation

public enum VersionNaming {
    public static func originalName(of url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: #" \(\d+\)$"#, with: "", options: .regularExpression)
        return url.pathExtension.isEmpty ? base : "\(base).\(url.pathExtension)"
    }

    public static func nextVersionURL(of url: URL, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let base = URL(fileURLWithPath: originalName(of: url)).deletingPathExtension().lastPathComponent
        let folder = url.deletingLastPathComponent()
        var counter = 2
        var next = folder.appendingPathComponent("\(base) (\(counter))").appendingPathExtension(url.pathExtension)
        while exists(next) {
            counter += 1
            next = folder.appendingPathComponent("\(base) (\(counter))").appendingPathExtension(url.pathExtension)
        }
        return next
    }

    public static func commandOutputURL(for input: URL, pathExtension: String, exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }) -> URL {
        let candidate = input.deletingPathExtension().appendingPathExtension(pathExtension)
        return candidate == input || exists(candidate) ? nextVersionURL(of: candidate, exists: exists) : candidate
    }

    public static func videoCopyExtension(of url: URL) -> String {
        url.pathExtension.lowercased() == "mov" ? "mov" : "mp4"
    }
}
