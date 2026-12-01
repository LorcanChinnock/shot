import Foundation

public enum RecentCaptures {
    public static let limit = 4

    public static func newest(_ items: [GalleryItem]) -> [GalleryItem] {
        Gallery.latest(in: items, limit: limit)
    }

    public static func badge(for item: GalleryItem, duration: Double?) -> String? {
        switch item.kind {
        case .image:
            let type = item.url.pathExtension.uppercased()
            return type.isEmpty ? nil : type
        case .gif:
            return "GIF"
        case .video:
            return duration.map(Gallery.duration)
        }
    }
}
