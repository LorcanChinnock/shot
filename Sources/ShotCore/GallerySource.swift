import Foundation

public enum GallerySource: Hashable, Sendable {
    case library(GalleryFilter)
    case folder(String)
    case tag(String)

    public static let all = GallerySource.library(.all)

    public var filter: GalleryFilter {
        if case let .library(filter) = self { filter } else { .all }
    }

    public var folder: String? {
        if case let .folder(path) = self { path } else { nil }
    }

    public var tags: Set<String> {
        if case let .tag(name) = self { [name] } else { [] }
    }
}

extension GalleryFilter {
    public var libraryTitle: String {
        switch self {
        case .all: String(localized: "All Captures")
        case .screenshots: String(localized: "Screenshots")
        case .videos: String(localized: "Recordings")
        case .gifs: String(localized: "GIFs")
        }
    }
}

public struct GalleryCounts: Equatable, Sendable {
    public private(set) var library: [GalleryFilter: Int] = [:]
    public private(set) var folders: [String: Int] = [:]
    private var tagged: [String: Int] = [:]
    public private(set) var bytes = 0

    public static let empty = GalleryCounts()

    private init() {}

    public init(_ items: [GalleryItem], tagsOf: [URL: [String]]) {
        for filter in GalleryFilter.allCases {
            library[filter] = 0
        }
        for item in items {
            for filter in GalleryFilter.allCases where filter.includes(item.kind) {
                library[filter, default: 0] += 1
            }
            folders[item.folder, default: 0] += 1
            bytes += item.bytes
            for tag in Set((tagsOf[item.url] ?? []).map { $0.lowercased() }) {
                tagged[tag, default: 0] += 1
            }
        }
    }

    public func count(ofTag tag: String) -> Int {
        tagged[tag.lowercased()] ?? 0
    }

    public func count(of source: GallerySource) -> Int {
        switch source {
        case let .library(filter): library[filter] ?? 0
        case let .folder(path): folders[path] ?? 0
        case let .tag(name): count(ofTag: name)
        }
    }

    public func share(ofCapacity capacity: Int?) -> Double {
        guard let capacity, capacity > 0 else {
            return 0
        }
        return min(1, Double(bytes) / Double(capacity))
    }
}
