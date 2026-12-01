import Foundation

extension Gallery {
    static let sameMomentWindow: TimeInterval = 2

    public static func latest(in items: [GalleryItem]) -> GalleryItem? {
        latest(in: items, limit: 1).first
    }

    public static func latest(in items: [GalleryItem], limit: Int) -> [GalleryItem] {
        func key(_ item: GalleryItem, stem: String) -> String {
            item.url.deletingLastPathComponent().appendingPathComponent(stem).path + "." + item.url.pathExtension.lowercased()
        }
        var originals: [String: Date] = [:]
        for item in items where item.kind != .video {
            let (stem, version) = versioned(item.url.deletingPathExtension().lastPathComponent)
            if version == 1 {
                originals[key(item, stem: stem)] = item.date
            }
        }
        var newestInGroup: [String: (item: GalleryItem, version: Int, date: Date)] = [:]
        for item in items {
            let (stem, version) = versioned(item.url.deletingPathExtension().lastPathComponent)
            let original = originals[key(item, stem: stem)]
            let isSeparateCapture = item.kind == .video
                || version > 1 && original.map { abs(item.date.timeIntervalSince($0)) <= sameMomentWindow } == true
            let group = isSeparateCapture ? item.url.path : key(item, stem: stem)
            guard let current = newestInGroup[group] else {
                newestInGroup[group] = (item, version, item.date)
                continue
            }
            let date = max(current.date, item.date)
            newestInGroup[group] = version > current.version ? (item, version, date) : (current.item, current.version, date)
        }
        return newestInGroup.values
            .sorted { $0.date != $1.date ? $0.date > $1.date : $0.item.name < $1.item.name }
            .prefix(limit)
            .map(\.item)
    }

    static func versioned(_ stem: String) -> (stem: String, version: Int) {
        guard stem.hasSuffix(")"), let open = stem.lastIndex(of: "("), open > stem.startIndex,
              stem[stem.index(before: open)] == " ",
              case let digits = stem[stem.index(after: open)..<stem.index(before: stem.endIndex)],
              !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }), let number = Int(digits)
        else {
            return (stem, 1)
        }
        return (String(stem[..<stem.index(before: open)]), max(number, 1))
    }
}
