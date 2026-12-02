import CoreGraphics
import Foundation

public struct RecordedClick: Codable, Equatable, Sendable {
    public var time: Double
    public var x: Double
    public var y: Double

    public init(time: Double, x: Double, y: Double) {
        self.time = time
        self.x = x
        self.y = y
    }
}

public struct RecordedClicks: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var clicks: [RecordedClick]

    public init(clicks: [RecordedClick]) {
        version = Self.currentVersion
        self.clicks = clicks
    }

    public static func sidecarURL(for movie: URL) -> URL {
        movie.deletingLastPathComponent().appendingPathComponent(".\(movie.lastPathComponent).clicks")
    }

    public static func read(for movie: URL) -> RecordedClicks? {
        guard let data = try? Data(contentsOf: sidecarURL(for: movie)),
              let found = try? JSONDecoder().decode(RecordedClicks.self, from: data),
              found.version == currentVersion else {
            return nil
        }
        return found
    }

    public func write(for movie: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(self).write(to: Self.sidecarURL(for: movie), options: .atomic)
    }

    public static func move(from movie: URL, to renamed: URL) {
        let from = sidecarURL(for: movie)
        let to = sidecarURL(for: renamed)
        try? FileManager.default.removeItem(at: to)
        guard FileManager.default.fileExists(atPath: from.path) else {
            return
        }
        try? FileManager.default.moveItem(at: from, to: to)
    }

    public static func position(of point: CGPoint, inPage page: CGRect, outputSize: CGSize? = nil) -> (x: Double, y: Double)? {
        guard page.width > 0, page.height > 0, (page.minX...page.maxX).contains(point.x), (page.minY...page.maxY).contains(point.y) else {
            return nil
        }
        var x = Double((point.x - page.minX) / page.width)
        var y = Double((page.maxY - point.y) / page.height)
        if let outputSize, outputSize.width > 0, outputSize.height > 0 {
            let fit = AspectFit.rect(for: page.size, in: outputSize)
            x = Double((fit.minX + CGFloat(x) * fit.width) / outputSize.width)
            y = Double((fit.minY + CGFloat(y) * fit.height) / outputSize.height)
        }
        return (min(max(x, 0), 1), min(max(y, 0), 1))
    }
}

extension Project {
    public struct ClickPlacement: Equatable, Sendable {
        public var clipID: UUID
        public var click: RecordedClick
    }

    public func clickPlacements(of clicks: [RecordedClick], source: URL) -> [ClickPlacement] {
        main.clips.filter { $0.source == source }.flatMap { clip in
            clicks.compactMap { click in
                click.time >= clip.sourceStart && click.time < clip.sourceEnd
                    ? ClickPlacement(clipID: clip.id, click: RecordedClick(time: clip.timeline(ofSource: click.time) - clip.start, x: click.x, y: click.y))
                    : nil
            }
        }
    }

    public func clicksKept(_ clicks: [RecordedClick], source: URL) -> [RecordedClick] {
        clickPlacements(of: clicks, source: source)
            .compactMap { placement in
                clip(placement.clipID).map { RecordedClick(time: $0.start + placement.click.time, x: placement.click.x, y: placement.click.y) }
            }
            .sorted { $0.time < $1.time }
    }
}
