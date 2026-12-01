import CryptoKit
import Foundation

public enum MakeRoom {
    public static let largeBytes = 25_000_000

    public static func large(_ items: [GalleryItem], excluding copies: [GalleryItem] = []) -> [GalleryItem] {
        let listed = Set(copies.map(\.url))
        return items.filter { $0.bytes > largeBytes && !listed.contains($0.url) }.sorted { $0.bytes > $1.bytes }
    }

    public static func duplicateCopies(_ items: [GalleryItem], fingerprint: (URL) -> String?) -> [GalleryItem] {
        var copies: [GalleryItem] = []
        for group in Dictionary(grouping: items.filter { $0.bytes > 0 }, by: \.bytes).values where group.count > 1 {
            var byContents: [String: [GalleryItem]] = [:]
            for item in group {
                if let print = fingerprint(item.url) {
                    byContents[print, default: []].append(item)
                }
            }
            for same in byContents.values where same.count > 1 {
                let oldestFirst = same.sorted { ($0.date, $0.url.path) < ($1.date, $1.url.path) }
                copies += oldestFirst.dropFirst()
            }
        }
        return copies.sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.url.path < $1.url.path }
    }

    public static func fingerprint(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return nil
        }
        defer { try? handle.close() }
        var hasher = SHA256()
        do {
            while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
                hasher.update(data: chunk)
            }
        } catch {
            return nil
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func bytes(_ items: [GalleryItem]) -> Int {
        items.reduce(0) { $0 + $1.bytes }
    }
}
