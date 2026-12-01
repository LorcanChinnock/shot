import Foundation

public enum RecentColors {
    public static let limit = 7

    public static func adding(_ color: RGBA, to list: [RGBA]) -> [RGBA] {
        guard !RGBA.presets.contains(where: { $0.hex == color.hex }) else {
            return list
        }
        return Array(([color] + list.filter { $0.hex != color.hex }).prefix(limit))
    }

    public static func decode(_ data: Data) -> [RGBA] {
        guard !data.isEmpty else {
            return []
        }
        return (try? JSONDecoder().decode([RGBA].self, from: data)) ?? []
    }

    public static func encode(_ list: [RGBA]) -> Data {
        (try? JSONEncoder().encode(list)) ?? Data()
    }
}
