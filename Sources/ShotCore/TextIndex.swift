import Foundation

public struct TextIndex: Codable, Equatable, Sendable {
    public struct File: Hashable, Sendable {
        public var path: String
        public var bytes: Int
        public var modified: Date

        public init(path: String, bytes: Int, modified: Date) {
            self.path = path
            self.bytes = bytes
            self.modified = modified
        }
    }

    public struct Entry: Codable, Equatable, Sendable {
        public var bytes: Int
        public var modified: Double
        public var text: String

        func isFor(_ file: File) -> Bool {
            bytes == file.bytes && modified == file.modified.timeIntervalSinceReferenceDate
        }
    }

    public static let currentVersion = 1
    public var version = currentVersion
    public var entries: [String: Entry] = [:]

    public init() {}

    public static func reads(_ url: URL) -> Bool {
        GalleryKind(fileExtension: url.pathExtension) == .image
    }

    public func text(of file: File) -> String? {
        entries[file.path].flatMap { $0.isFor(file) ? $0.text : nil }
    }

    public mutating func set(_ text: String, for file: File) {
        entries[file.path] = Entry(bytes: file.bytes, modified: file.modified.timeIntervalSinceReferenceDate, text: text)
    }

    public mutating func reconcile(folder: String, files: [File]) -> [File] {
        let folder = Self.standardized(folder)
        let present = Set(files.map(\.path))
        var gone: [String: Entry] = [:]
        for (path, entry) in entries where !present.contains(path) && Self.isInside(Self.parent(of: path), folder) {
            gone[path] = entry
            entries[path] = nil
        }
        var unread: [File] = []
        for file in files where text(of: file) == nil {
            if let (path, entry) = gone.first(where: { $0.value.isFor(file) }) {
                gone[path] = nil
                entries[file.path] = entry
            } else {
                unread.append(file)
            }
        }
        return unread.sorted { $0.modified != $1.modified ? $0.modified > $1.modified : $0.path < $1.path }
    }

    public func folded(_ files: [File]) -> [String: String] {
        var folded: [String: String] = [:]
        for file in files {
            if let text = text(of: file), !text.isEmpty {
                folded[file.path] = TextSearch.searchable(text)
            }
        }
        return folded
    }

    public func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    public static func decoded(_ data: Data?) -> TextIndex {
        guard let data, let index = try? JSONDecoder().decode(TextIndex.self, from: data), index.version == currentVersion else {
            return TextIndex()
        }
        return index
    }

    static func parent(of path: String) -> String {
        URL(fileURLWithPath: path).deletingLastPathComponent().standardizedFileURL.path
    }

    static func isInside(_ directory: String, _ folder: String) -> Bool {
        directory == folder || directory.hasPrefix(folder.hasSuffix("/") ? folder : folder + "/")
    }

    static func standardized(_ path: String) -> String {
        URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL.path
    }
}

public enum TextSearch {
    public static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    public static func searchable(_ text: String) -> String {
        var folded = folded(text)
        folded.makeContiguousUTF8()
        return folded
    }

    public static func contains(_ text: String, _ query: String) -> Bool {
        text.utf8.withContiguousStorageIfAvailable { haystack in
            query.utf8.withContiguousStorageIfAvailable { needle in
                guard let base = haystack.baseAddress, let wanted = needle.baseAddress, !needle.isEmpty else {
                    return needle.isEmpty
                }
                return memmem(base, haystack.count, wanted, needle.count) != nil
            }
        }.flatMap { $0 } ?? text.contains(query)
    }

    public static func query(_ query: String) -> String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : searchable(trimmed)
    }

    public static func lines(in text: String, matching query: String) -> [String] {
        guard let wanted = self.query(query) else {
            return []
        }
        return text.split(separator: "\n").filter { folded(String($0)).contains(wanted) }.map(String.init)
    }
}
