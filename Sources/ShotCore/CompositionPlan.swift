import CoreGraphics
import Foundation

public enum CompositionBuilder {
    public enum BuildError: LocalizedError {
        case noVideo(String)
        case cannotInsert(String)

        public var errorDescription: String? {
            switch self {
            case .noVideo(let name): String(localized: "\(name) has no video to show")
            case .cannotInsert(let name): String(localized: "Couldn't add \(name) to the video")
            }
        }
    }
}

public struct VideoSegment: Equatable, Sendable {
    public enum Layer: Equatable, Sendable {
        case clip(UUID)
        case annotation(UUID)
    }

    public var range: Range<Double>
    public var layers: [Layer]

    public var clips: [UUID] {
        layers.compactMap { if case let .clip(id) = $0 { id } else { nil } }
    }

    public var annotations: [UUID] {
        layers.compactMap { if case let .annotation(id) = $0 { id } else { nil } }
    }
}

extension Project {
    public var videoTracks: [Track] {
        tracks.filter { $0.kind == .video && !$0.isHidden }
    }

    public func videoSegments() -> [VideoSegment] {
        let total = duration
        let shown = tracks.filter { $0.kind != .audio && !$0.isHidden }
        let clipEdges = shown.flatMap { track in track.clips.flatMap { [$0.start, $0.end] } }
        let annotationEdges = shown.flatMap { track in track.annotations.flatMap { [$0.start, $0.end] } }
        let edges = Set(clipEdges + annotationEdges + [0, total]).filter { $0 >= 0 && $0 <= total }.sorted()
        var segments: [VideoSegment] = []
        var start = 0.0
        for (from, to) in zip(edges, edges.dropFirst()) where to - from >= Self.shortestClip {
            let active = shown.flatMap { track in
                track.clips.filter { $0.start <= from + 1e-9 && $0.end >= to - 1e-9 }.map { VideoSegment.Layer.clip($0.id) }
                    + track.annotations.filter { $0.start <= from + 1e-9 && $0.end >= to - 1e-9 }.map { VideoSegment.Layer.annotation($0.id) }
            }
            if let last = segments.last, last.layers == active {
                segments[segments.count - 1].range = last.range.lowerBound..<to
            } else {
                segments.append(VideoSegment(range: start..<to, layers: active))
            }
            start = to
        }
        return segments
    }
}

public enum LayerGeometry {
    static func evenSize(_ size: CGSize) -> CGSize {
        CGSize(width: max(2, (size.width / 2).rounded() * 2), height: max(2, (size.height / 2).rounded() * 2))
    }

    public static func transform(for clip: Clip, canvas: CGSize) -> CGAffineTransform {
        guard clip.size.width > 0, clip.size.height > 0 else {
            return .identity
        }
        let fit = min(canvas.width / clip.size.width, canvas.height / clip.size.height) * clip.transform.scale
        return CGAffineTransform(translationX: -clip.size.width / 2, y: -clip.size.height / 2)
            .concatenating(CGAffineTransform(scaleX: fit, y: fit))
            .concatenating(CGAffineTransform(rotationAngle: clip.transform.rotation))
            .concatenating(CGAffineTransform(translationX: canvas.width / 2 + clip.transform.offset.width, y: canvas.height / 2 + clip.transform.offset.height))
    }

    public static func frame(of clip: Clip, canvas: CGSize) -> CGRect {
        keptRect(of: clip).applying(transform(for: clip, canvas: canvas))
    }

    public static func keptRect(of clip: Clip) -> CGRect {
        clip.crop?.keptRect(in: clip.size) ?? CGRect(origin: .zero, size: clip.size)
    }

    public static func keptTransform(for clip: Clip, canvas: CGSize) -> CGAffineTransform {
        let kept = keptRect(of: clip)
        return CGAffineTransform(translationX: kept.minX, y: kept.minY).concatenating(transform(for: clip, canvas: canvas))
    }

    public static func imageTransform(orientation: CGAffineTransform, geometry: CGAffineTransform, sourceHeight: CGFloat, canvasHeight: CGFloat) -> CGAffineTransform {
        let flipSource = CGAffineTransform(scaleX: 1, y: -1).concatenating(CGAffineTransform(translationX: 0, y: sourceHeight))
        let flipCanvas = CGAffineTransform(scaleX: 1, y: -1).concatenating(CGAffineTransform(translationX: 0, y: canvasHeight))
        return flipSource.concatenating(orientation).concatenating(geometry).concatenating(flipCanvas)
    }
}
