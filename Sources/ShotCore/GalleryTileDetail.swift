import Foundation

extension Gallery {
    public static func tileDetail(for item: GalleryItem, sort: GallerySort, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let type = item.url.pathExtension.uppercased()
        let detail: String
        switch sort {
        case .newest, .oldest:
            var style = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
            style.timeZone = timeZone
            detail = item.date.formatted(style)
        case .size:
            detail = item.bytes.formatted(.byteCount(style: .file).locale(locale))
        case .name:
            var style = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)
            style.timeZone = timeZone
            detail = item.date.formatted(style)
        }
        return type.isEmpty ? detail : "\(type) · \(detail)"
    }
}
