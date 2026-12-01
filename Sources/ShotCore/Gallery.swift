import Foundation
import UniformTypeIdentifiers

public enum GalleryKind: String, Sendable {
    case image, video, gif

    public init?(fileExtension: String) {
        guard let type = UTType(filenameExtension: fileExtension) else {
            return nil
        }
        if type.conforms(to: .gif) {
            self = .gif
        } else if type.conforms(to: .movie) {
            self = .video
        } else if type.conforms(to: .image) {
            self = .image
        } else {
            return nil
        }
    }

    public var isEditable: Bool { self != .gif }
}

public struct GalleryItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let kind: GalleryKind
    public let date: Date
    public let bytes: Int
    public let modified: Date
    public let folder: String

    public var id: URL { url }
    public var name: String { url.lastPathComponent }
    public var textFile: TextIndex.File { TextIndex.File(path: url.path, bytes: bytes, modified: modified) }

    public init(url: URL, kind: GalleryKind, date: Date, bytes: Int, modified: Date? = nil, folder: String = "") {
        self.url = url
        self.kind = kind
        self.date = date
        self.bytes = bytes
        self.modified = modified ?? date
        self.folder = folder
    }
}

public enum GalleryFilter: String, CaseIterable, Sendable {
    case all, screenshots, videos, gifs

    public var title: String {
        switch self {
        case .all: String(localized: "All")
        case .screenshots: String(localized: "Screenshots")
        case .videos: String(localized: "Videos")
        case .gifs: String(localized: "GIFs")
        }
    }

    func includes(_ kind: GalleryKind) -> Bool {
        switch self {
        case .all: true
        case .screenshots: kind == .image
        case .videos: kind == .video
        case .gifs: kind == .gif
        }
    }
}

public enum GallerySort: String, CaseIterable, Sendable {
    case newest, oldest, name, size

    public var title: String {
        switch self {
        case .newest: String(localized: "Newest first")
        case .oldest: String(localized: "Oldest first")
        case .name: String(localized: "Name")
        case .size: String(localized: "Largest first")
        }
    }

    public var isByDate: Bool { self == .newest || self == .oldest }
}

public struct GallerySection: Identifiable, Equatable, Sendable {
    public let title: String
    public let items: [GalleryItem]

    public var id: String { title }
}

public enum Gallery {
    public static let tileSizes: ClosedRange<Double> = 120...320
    public static let defaultTileSize: Double = 190

    public static func tileSize(_ size: Double, zoomedBy factor: Double) -> Double {
        min(max(size * factor, tileSizes.lowerBound), tileSizes.upperBound)
    }

    public static func zoomFactor(scrollDelta delta: Double, precise: Bool) -> Double {
        1 + delta * (precise ? 0.01 : 0.1)
    }

    static let maxFolderDepth = 16

    public static func grid(available: Double, tileSize: Double, spacing: Double) -> (columns: Int, cell: Double) {
        let columns = max(1, Int(((available + spacing) / (tileSize + spacing)).rounded(.down)))
        return (columns, min(tileSize, max(available, 1)))
    }

    public static func items(in folder: URL, subfolders: Bool = true, fileManager: FileManager = .default) -> [GalleryItem] {
        let found = files(in: folder, folder: "", fileManager: fileManager)
        guard subfolders else {
            return found
        }
        return found + folders(in: folder, fileManager: fileManager).flatMap { path in
            files(in: folderURL(path, in: folder), folder: path, fileManager: fileManager)
        }
    }

    public static func folders(in folder: URL, fileManager: FileManager = .default) -> [String] {
        var found: [String] = []
        func walk(_ directory: URL, prefix: String, depth: Int) {
            let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .isSymbolicLinkKey]
            let urls = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
            let names = urls.compactMap { url -> String? in
                guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isDirectory == true,
                      values.isPackage != true, values.isSymbolicLink != true else {
                    return nil
                }
                return url.lastPathComponent
            }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            for name in names {
                let path = prefix.isEmpty ? name : prefix + "/" + name
                found.append(path)
                if depth < maxFolderDepth {
                    walk(directory.appendingPathComponent(name, isDirectory: true), prefix: path, depth: depth + 1)
                }
            }
        }
        walk(folder, prefix: "", depth: 1)
        return found
    }

    private static func files(in directory: URL, folder: String, fileManager: FileManager) -> [GalleryItem] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .creationDateKey, .fileSizeKey, .isRegularFileKey]
        let urls = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        return urls.compactMap { url in
            guard let kind = GalleryKind(fileExtension: url.pathExtension),
                  let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else {
                return nil
            }
            let date = values.creationDate ?? values.contentModificationDate ?? .distantPast
            return GalleryItem(url: url, kind: kind, date: date, bytes: values.fileSize ?? 0, modified: values.contentModificationDate ?? date, folder: folder)
        }
    }

    public static func recentImages(_ items: [GalleryItem], excluding url: URL?, limit: Int) -> [GalleryItem] {
        let excluded = url?.standardizedFileURL
        return Array(items.filter { $0.kind == .image && $0.url.standardizedFileURL != excluded }.sorted { $0.date > $1.date }.prefix(limit))
    }

    public static func visible(
        _ items: [GalleryItem], filter: GalleryFilter, sort: GallerySort, query: String, texts: [URL: String] = [:],
        folder: String? = nil, tags: Set<String> = [], tagsOf: [URL: [String]] = [:]
    ) -> [GalleryItem] {
        let parsed = GalleryQuery(query)
        let query = parsed.text
        let required = Array(tags) + parsed.tags
        let folded = texts.isEmpty ? nil : TextSearch.query(query)
        let matching = items.filter { item in
            guard filter.includes(item.kind), folder.map({ $0 == item.folder }) ?? true,
                  required.isEmpty || GalleryTags.has(tagsOf[item.url] ?? [], all: required) else {
                return false
            }
            return query.isEmpty || item.name.localizedStandardContains(query) || folded.map { query in texts[item.url].map { TextSearch.contains($0, query) } == true } == true
        }
        return matching.sorted { a, b in
            switch sort {
            case .newest: a.date != b.date ? a.date > b.date : a.name < b.name
            case .oldest: a.date != b.date ? a.date < b.date : a.name < b.name
            case .name: a.name.localizedStandardCompare(b.name) == .orderedAscending
            case .size: a.bytes != b.bytes ? a.bytes > b.bytes : a.name < b.name
            }
        }
    }

    public static func sections(_ items: [GalleryItem], sort: GallerySort, now: Date = Date(), calendar: Calendar = .current, locale: Locale = .current) -> [GallerySection] {
        guard sort.isByDate else {
            return items.isEmpty ? [] : [GallerySection(title: "", items: items)]
        }
        let recent = [
            (String(localized: "Today"), calendar.dateInterval(of: .day, for: now)),
            (String(localized: "Yesterday"), calendar.date(byAdding: .day, value: -1, to: now).flatMap { calendar.dateInterval(of: .day, for: $0) }),
            (String(localized: "This Week"), calendar.dateInterval(of: .weekOfYear, for: now)),
            (String(localized: "This Month"), calendar.dateInterval(of: .month, for: now)),
        ].compactMap { title, interval in interval.map { (title: title, dates: $0.start..<$0.end) } }
        lazy var monthFormatter = {
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.locale = locale
            formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
            return formatter
        }()
        var lastMonth: (title: String, dates: Range<Date>)?
        var order: [String] = []
        var buckets: [String: [GalleryItem]] = [:]
        for item in items {
            let title: String
            if let match = recent.first(where: { $0.dates.contains(item.date) }) {
                title = match.title
            } else if let lastMonth, lastMonth.dates.contains(item.date) {
                title = lastMonth.title
            } else {
                title = monthFormatter.string(from: item.date)
                lastMonth = calendar.dateInterval(of: .month, for: item.date).map { (title: title, dates: $0.start..<$0.end) }
            }
            if buckets[title] == nil {
                order.append(title)
            }
            buckets[title, default: []].append(item)
        }
        return order.map { GallerySection(title: $0, items: buckets[$0] ?? []) }
    }

    public static func renamedURL(of url: URL, to name: String) -> URL? {
        var base = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let ext = url.pathExtension
        if !ext.isEmpty, base.lowercased().hasSuffix("." + ext.lowercased()) {
            base = String(base.dropLast(ext.count + 1))
        }
        guard !base.isEmpty, !base.hasPrefix(".") else {
            return nil
        }
        return url.deletingLastPathComponent().appendingPathComponent(base).appendingPathExtension(ext)
    }

    public static func restore(_ moves: [(trashed: URL, original: URL)]) -> [URL] {
        let manager = FileManager.default
        return moves.compactMap { move in
            guard !manager.fileExists(atPath: move.original.path), (try? manager.moveItem(at: move.trashed, to: move.original)) != nil else {
                return nil
            }
            return move.original
        }
    }

    public static func toggled(_ selection: Set<URL>, _ url: URL) -> Set<URL> {
        selection.symmetricDifference([url])
    }

    public static func allSelected(_ selection: Set<URL>, in visible: [GalleryItem]) -> Bool {
        !visible.isEmpty && visible.allSatisfy { selection.contains($0.url) }
    }

    public static func canEdit(_ items: [GalleryItem], hasProject: (URL) -> Bool = { _ in false }) -> Bool {
        !items.isEmpty && items.allSatisfy { $0.kind.isEditable || $0.kind == .gif && hasProject($0.url) }
    }

    public struct SelectionSummary: Equatable, Sendable {
        public let count: Int
        public let canEdit: Bool
        public let sharedFolder: String?
        public let singleKind: GalleryKind?

        public init(_ items: [GalleryItem]) {
            count = items.count
            canEdit = Gallery.canEdit(items) { _ in true }
            let folders = Set(items.map(\.folder))
            sharedFolder = folders.count == 1 ? folders.first : nil
            singleKind = items.count == 1 ? items[0].kind : nil
        }

        public var singleItemActions: [SingleItemAction] {
            switch singleKind {
            case .image: [.rename, .pin]
            case .video: [.exportGIF, .rename]
            case .gif: [.rename]
            case nil: []
            }
        }
    }

    public enum SingleItemAction: Sendable {
        case rename, pin, exportGIF
    }

    public static func moved(from index: Int?, by step: Int, count: Int) -> Int? {
        guard count > 0 else {
            return nil
        }
        guard let index else {
            return step > 0 ? 0 : count - 1
        }
        return min(max(index + step, 0), count - 1)
    }

    public static func movedVertically(from index: Int?, sectionSizes: [Int], down: Bool, columns: Int) -> Int? {
        let total = sectionSizes.reduce(0, +)
        guard total > 0, columns > 0 else {
            return nil
        }
        guard let index else {
            return down ? 0 : total - 1
        }
        var start = 0
        var section = 0
        while section < sectionSizes.count - 1, index >= start + sectionSizes[section] {
            start += sectionSizes[section]
            section += 1
        }
        let size = sectionSizes[section]
        let offset = index - start
        let column = offset % columns
        if down {
            if offset / columns < (size - 1) / columns {
                return start + min(offset + columns, size - 1)
            }
            guard section + 1 < sectionSizes.count else {
                return index
            }
            let nextSize = sectionSizes[section + 1]
            return start + size + min(column, nextSize - 1)
        }
        if offset >= columns {
            return index - columns
        }
        guard section > 0 else {
            return index
        }
        let previousSize = sectionSizes[section - 1]
        let previousStart = start - previousSize
        return previousStart + min((previousSize - 1) / columns * columns + column, previousSize - 1)
    }

    public static func duration(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600, minutes = total / 60 % 60, secs = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, secs) : String(format: "%d:%02d", minutes, secs)
    }

    public static let animatedChangeLimit = 12

    public static func animatedArrivals(from old: [GalleryItem], to new: [GalleryItem]) -> Set<URL>? {
        guard !old.isEmpty else {
            return nil
        }
        let before = Set(old.map(\.url))
        let after = Set(new.map(\.url))
        let added = after.subtracting(before)
        let changed = added.count + before.subtracting(after).count
        guard changed > 0, changed <= animatedChangeLimit else {
            return nil
        }
        return added
    }
}
