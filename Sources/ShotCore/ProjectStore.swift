import Foundation

public struct ProjectStore: Sendable {
    public enum StoreError: Error, Equatable {
        case noFile
        case noKey
    }

    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public init(bundleID: String) {
        self.init(folder: AppSupport.folder(bundleID: bundleID).appendingPathComponent("Projects", isDirectory: true))
    }

    @discardableResult
    public func save<Document: Codable & Sendable>(_ document: Document?, for file: URL, id: String?, original: URL? = nil) throws -> ProjectEntry {
        guard let located = ProjectFile(at: file) else {
            throw StoreError.noFile
        }
        guard let key = id ?? ProjectKey.id(identifying: located), let name = ProjectKey.fileName(for: key) else {
            throw StoreError.noKey
        }
        let saved = ProjectEntry(id: key, stamped: id != nil, file: located, original: original.flatMap { ProjectFile(at: $0) })
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try ProjectEntry.encoder().encode(StoredProject(entry: saved, document: document)).write(to: folder.appendingPathComponent(name), options: .atomic)
        if id == nil {
            for stale in ids().filter(ProjectKey.isIdentity) where stale != key && entry(stale)?.file.path == located.path {
                remove(stale)
            }
        }
        return saved
    }

    public var originalsFolder: URL { folder.appendingPathComponent("Originals", isDirectory: true) }

    public func keepOriginal(copying file: URL) throws -> URL {
        try FileManager.default.createDirectory(at: originalsFolder, withIntermediateDirectories: true)
        let copy = originalsFolder.appendingPathComponent(UUID().uuidString).appendingPathExtension(file.pathExtension)
        try FileManager.default.copyItem(at: file, to: copy)
        return copy
    }

    public func keptOriginalsSize() -> Int64 {
        let files = (try? FileManager.default.contentsOfDirectory(at: originalsFolder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    public func removeKeptOriginals() {
        removeOriginals(except: [])
    }

    public func keeps(_ file: URL) -> Bool {
        file.standardizedFileURL.deletingLastPathComponent().path == originalsFolder.standardizedFileURL.path
    }

    public func project<Document: Codable & Sendable>(for file: URL, as type: Document.Type = Document.self) -> StoredProject<Document>? {
        guard let id = id(of: file), let data = read(id) else {
            return nil
        }
        return try? ProjectEntry.decoder().decode(StoredProject<Document>.self, from: data)
    }

    public func entry(for file: URL) -> ProjectEntry? {
        guard let id = id(of: file) else {
            return nil
        }
        return entry(id)
    }

    @discardableResult
    public func prune() -> Int {
        let mounted = Set((FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeUUIDStringKey], options: []) ?? [])
            .compactMap { try? $0.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString })
        var pruned = 0
        var originals: Set<String> = []
        var allRead = true
        for id in ids() {
            guard let entry = entry(id) else {
                allRead = false
                continue
            }
            let volumeMounted = entry.file.volume.map(mounted.contains) ?? true
            if !ProjectPruning.keeps(entry, sightings: sightings(of: entry), volumeMounted: volumeMounted) {
                remove(id)
                pruned += 1
            } else if let original = entry.original {
                originals.insert(URL(fileURLWithPath: original.path).standardizedFileURL.path)
            }
        }
        if allRead {
            removeOriginals(except: originals)
        }
        return pruned
    }

    public func storedTexts() -> [String]? {
        var texts: [String] = []
        for id in ids() {
            guard let data = read(id), let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            texts.append(text)
        }
        return texts
    }

    private func id(of file: URL) -> String? {
        if ProjectKey.stamps(pathExtension: file.pathExtension) {
            return ProjectStamp.id(ofFileAt: file)
        }
        guard let located = ProjectFile(at: file) else {
            return nil
        }
        if let key = ProjectKey.id(identifying: located), let entry = entry(key), entry.isFile(ProjectSighting(file: located)) {
            return key
        }
        return identityEntry(matching: located)?.id
    }

    private func identityEntry(matching file: ProjectFile) -> ProjectEntry? {
        ids().lazy.filter(ProjectKey.isIdentity).compactMap(entry).first { $0.isFile(ProjectSighting(file: file)) }
    }

    private func sightings(of entry: ProjectEntry) -> [ProjectSighting] {
        var urls = [URL(fileURLWithPath: entry.file.path)]
        if let moved = entry.file.resolvedBookmark(), moved.standardizedFileURL.path != urls[0].standardizedFileURL.path {
            urls.append(moved)
        }
        var sightings: [ProjectSighting] = []
        for url in urls {
            guard let file = ProjectFile(at: url, bookmark: false) else {
                continue
            }
            sightings.append(ProjectSighting(file: file, stampedID: entry.stamped ? ProjectStamp.id(ofFileAt: url) : nil))
        }
        return sightings
    }

    private func ids() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap(ProjectKey.id(fromFileName:))
    }

    private func read(_ id: String) -> Data? {
        ProjectKey.fileName(for: id).flatMap { try? Data(contentsOf: folder.appendingPathComponent($0)) }
    }

    private func entry(_ id: String) -> ProjectEntry? {
        read(id).flatMap { try? ProjectEntry.decoder().decode(ProjectEntry.self, from: $0) }
    }

    private func removeOriginals(except used: Set<String>) {
        let kept = (try? FileManager.default.contentsOfDirectory(at: originalsFolder, includingPropertiesForKeys: nil)) ?? []
        for file in kept where !used.contains(file.standardizedFileURL.path) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func remove(_ id: String) {
        if let name = ProjectKey.fileName(for: id) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

public enum ProjectStamp {
    public static func id(ofFileAt url: URL) -> String? {
        switch url.pathExtension.lowercased() {
        case "mp4", "mov":
            guard let handle = try? FileHandle(forReadingFrom: url) else {
                return nil
            }
            defer { try? handle.close() }
            return ownBoxes(in: handle).last?.id
        default:
            return ImageCodec.projectID(ofFileAt: url)
        }
    }

    public static func stamp(movieAt url: URL, id: String) throws {
        let copy = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).\(url.pathExtension)")
        defer { try? FileManager.default.removeItem(at: copy) }
        try FileManager.default.copyItem(at: url, to: copy)
        let handle = try FileHandle(forUpdating: copy)
        defer { try? handle.close() }
        let fileSize = try handle.seekToEnd()
        guard MovieStampBox.tiles(boxes(in: handle, fileSize: fileSize), fileSize: fileSize) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for own in ownBoxes(in: handle) {
            try handle.seek(toOffset: own.box.offset + 4)
            try handle.write(contentsOf: Data("free".utf8))
        }
        try handle.seek(toOffset: fileSize)
        try handle.write(contentsOf: MovieStampBox.box(id: id))
        try handle.synchronize()
        _ = try FileManager.default.replaceItemAt(url, withItemAt: copy)
    }

    private static func boxes(in handle: FileHandle, fileSize: UInt64) -> [MovieStampBox.Box] {
        var boxes: [MovieStampBox.Box] = []
        var offset: UInt64 = 0
        while offset < fileSize {
            guard (try? handle.seek(toOffset: offset)) != nil, let header = try? handle.read(upToCount: 16),
                  let box = MovieStampBox.box(header: header, at: offset, fileSize: fileSize)
            else {
                break
            }
            boxes.append(box)
            offset += box.size
        }
        return boxes
    }

    private static func ownBoxes(in handle: FileHandle) -> [(box: MovieStampBox.Box, id: String)] {
        guard let fileSize = try? handle.seekToEnd() else {
            return []
        }
        return boxes(in: handle, fileSize: fileSize).compactMap { box in
            let length = box.size - box.headerSize
            guard box.type == "uuid", length <= MovieStampBox.longestOwnUUIDBody, (try? handle.seek(toOffset: box.offset + box.headerSize)) != nil,
                  let body = try? handle.read(upToCount: Int(length)), let id = MovieStampBox.id(inUUIDBody: body)
            else {
                return nil
            }
            return (box, id)
        }
    }
}

extension ProjectFile {
    public init?(at url: URL, bookmark: Bool = true) {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .volumeUUIDStringKey, .fileSizeKey, .contentModificationDateKey]
        var url = url
        url.removeAllCachedResourceValues()
        guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else {
            return nil
        }
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        let bookmarkData = bookmark ? try? url.bookmarkData() : nil
        let volume = values.volumeUUIDString
        self.init(
            path: url.standardizedFileURL.path,
            bookmark: bookmarkData,
            volume: volume,
            number: (attributes?[.systemFileNumber] as? NSNumber)?.uint64Value,
            size: values.fileSize.map(Int64.init),
            modified: values.contentModificationDate
        )
    }

    public func resolvedBookmark() -> URL? {
        guard let bookmark else {
            return nil
        }
        var stale = false
        return try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting], relativeTo: nil, bookmarkDataIsStale: &stale)
    }

    public func locate() -> URL? {
        if let moved = resolvedBookmark(), FileManager.default.fileExists(atPath: moved.path) {
            return moved
        }
        return FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
    }
}
