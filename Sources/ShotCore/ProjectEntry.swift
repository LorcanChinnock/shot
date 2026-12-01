import Foundation

public struct ProjectFile: Codable, Equatable, Sendable {
    public var path: String
    public var bookmark: Data?
    public var volume: String?
    public var number: UInt64?
    public var size: Int64?
    public var modified: Date?

    public init(path: String, bookmark: Data? = nil, volume: String? = nil, number: UInt64? = nil, size: Int64? = nil, modified: Date? = nil) {
        self.path = path
        self.bookmark = bookmark
        self.volume = volume
        self.number = number
        self.size = size
        self.modified = modified.map { Date(timeIntervalSince1970: $0.timeIntervalSince1970.rounded(.down)) }
    }

    public func matches(_ other: ProjectFile) -> Bool {
        if let volume, let number, volume == other.volume, number == other.number {
            return true
        }
        return path == other.path && size != nil && size == other.size && modified != nil && modified == other.modified
    }
}

public struct ProjectEntry: Codable, Equatable, Sendable {
    public static let currentSchema = "shot.project/1"

    public var schema: String
    public var id: String
    public var stamped: Bool
    public var file: ProjectFile
    public var original: ProjectFile?

    public init(id: String, stamped: Bool, file: ProjectFile, original: ProjectFile? = nil) {
        schema = Self.currentSchema
        self.id = id
        self.stamped = stamped
        self.file = file
        self.original = original
    }

    public func isFile(_ sighting: ProjectSighting) -> Bool {
        stamped ? sighting.stampedID == id : file.matches(sighting.file)
    }

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

public struct StoredProject<Document: Codable & Sendable>: Codable, Sendable {
    public var entry: ProjectEntry
    public var document: Document?

    public init(entry: ProjectEntry, document: Document?) {
        self.entry = entry
        self.document = document
    }

    private enum CodingKeys: String, CodingKey {
        case document
    }

    public init(from decoder: Decoder) throws {
        entry = try ProjectEntry(from: decoder)
        document = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(Document.self, forKey: .document)
    }

    public func encode(to encoder: Encoder) throws {
        try entry.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(document, forKey: .document)
    }
}

extension StoredProject: Equatable where Document: Equatable {}

public struct ProjectSighting: Equatable, Sendable {
    public var file: ProjectFile
    public var stampedID: String?

    public init(file: ProjectFile, stampedID: String? = nil) {
        self.file = file
        self.stampedID = stampedID
    }
}

public enum ProjectKey {
    public static func stamps(pathExtension: String) -> Bool {
        ["png", "jpg", "jpeg", "mp4", "mov"].contains(pathExtension.lowercased())
    }

    public static func newID() -> String {
        UUID().uuidString
    }

    public static func id(identifying file: ProjectFile) -> String? {
        guard let volume = file.volume, let number = file.number else {
            return nil
        }
        return "file-\(volume)-\(number)"
    }

    public static func isIdentity(_ id: String) -> Bool {
        id.hasPrefix("file-")
    }

    public static func fileName(for id: String) -> String? {
        guard !id.isEmpty, id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }) else {
            return nil
        }
        return id + ".json"
    }

    public static func id(fromFileName name: String) -> String? {
        guard name.hasSuffix(".json") else {
            return nil
        }
        let id = String(name.dropLast(5))
        return fileName(for: id) == name ? id : nil
    }
}

public enum ProjectPruning {
    public static func keeps(_ entry: ProjectEntry, sightings: [ProjectSighting], volumeMounted: Bool) -> Bool {
        sightings.contains(where: entry.isFile) || !volumeMounted
    }
}
