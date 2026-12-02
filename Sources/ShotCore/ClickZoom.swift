import CoreGraphics
import Foundation

public enum ClickZoom {
    public static let scale = 1.5
    public static let leadIn = 0.5
    public static let hold = 1.0
    public static let easeOut = 0.6
    public static let panTime = 0.6
    public static let mergeGap = 3.0
    public static let shortestEase = 0.25

    public struct Keys: Equatable, Sendable {
        public var position: [Keyframe<CGSize>] = []
        public var scale: [Keyframe<Double>] = []

        public var isEmpty: Bool { position.isEmpty }
    }

    private struct Stop {
        var time: Double
        var zoomed: Bool
        var focus: CGPoint
    }

    public static func canZoom(_ clip: Clip, canvas: CGSize) -> Bool {
        clip.size.width > 0 && clip.size.height > 0 && canvas.width > 0 && canvas.height > 0 && clip.transform.rotation == 0
    }

    public static func keys(for clicks: [RecordedClick], in clip: Clip, canvas: CGSize, visible: CGRect) -> Keys {
        guard canZoom(clip, canvas: canvas) else {
            return Keys()
        }
        let length = clip.length
        let sorted = clicks.filter { $0.time >= 0 && $0.time < length }.sorted { $0.time < $1.time }
        let focuses = sorted.map { (time: $0.time, point: CGPoint(x: $0.x * clip.size.width, y: $0.y * clip.size.height)) }
        var stops: [Stop] = []
        var index = 0
        while index < focuses.count {
            var end = index
            while end + 1 < focuses.count, focuses[end + 1].time - focuses[end].time <= mergeGap {
                end += 1
            }
            let group = Array(focuses[index...end])
            let start = max(0, group[0].time - leadIn)
            stops.append(Stop(time: start, zoomed: false, focus: group[0].point))
            stops.append(Stop(time: max(group[0].time, start + shortestEase), zoomed: true, focus: group[0].point))
            for (previous, next) in zip(group, group.dropFirst()) {
                stops.append(Stop(time: max(previous.time, next.time - panTime), zoomed: true, focus: previous.point))
                stops.append(Stop(time: next.time, zoomed: true, focus: next.point))
            }
            let last = group[group.count - 1]
            stops.append(Stop(time: last.time + hold, zoomed: true, focus: last.point))
            stops.append(Stop(time: last.time + hold + easeOut, zoomed: false, focus: last.point))
            index = end + 1
        }
        var keys = Keys()
        let zoomedScale = clip.transform.scale * scale
        for stop in stops {
            let time = min(stop.time, length)
            guard keys.scale.last.map({ time > $0.time + Keyframes.tolerance }) ?? true else {
                continue
            }
            keys.scale.append(Keyframe(time: time, value: stop.zoomed ? zoomedScale : clip.transform.scale, easing: .easeInOut))
            keys.position.append(Keyframe(time: time, value: stop.zoomed ? offset(centering: stop.focus, scale: zoomedScale, clip: clip, canvas: canvas, visible: visible) : clip.transform.offset, easing: .easeInOut))
        }
        return keys
    }

    public static func offset(centering focus: CGPoint, scale: Double, clip: Clip, canvas: CGSize, visible: CGRect) -> CGSize {
        let fit = min(canvas.width / clip.size.width, canvas.height / clip.size.height) * scale
        let kept = LayerGeometry.keptRect(of: clip)
        return CGSize(
            width: axisOffset(focus: focus.x, kept: kept.minX...kept.maxX, size: clip.size.width, center: canvas.width / 2, factor: fit, visible: visible.minX...visible.maxX),
            height: axisOffset(focus: focus.y, kept: kept.minY...kept.maxY, size: clip.size.height, center: canvas.height / 2, factor: fit, visible: visible.minY...visible.maxY)
        )
    }

    private static func axisOffset(focus: CGFloat, kept: ClosedRange<CGFloat>, size: CGFloat, center: CGFloat, factor: CGFloat, visible: ClosedRange<CGFloat>) -> CGFloat {
        let target = (visible.lowerBound + visible.upperBound) / 2
        let atFocus = target - center - factor * (focus - size / 2)
        let least = visible.upperBound - center - factor * (kept.upperBound - size / 2)
        let most = visible.lowerBound - center - factor * (kept.lowerBound - size / 2)
        if least > most {
            return target - center - factor * ((kept.lowerBound + kept.upperBound) / 2 - size / 2)
        }
        return min(max(atFocus, least), most)
    }
}

extension Project {
    public enum ClickZoomState: Equatable, Sendable {
        case ready
        case noData
        case noClicks
        case alreadyZoomed
        case turned
    }

    private func clipsToZoom(clicks: [RecordedClick], source: URL) -> [UUID: [RecordedClick]] {
        Dictionary(grouping: clickPlacements(of: clicks, source: source), by: \.clipID).mapValues { $0.map(\.click) }
    }

    public func clickZoomState(clicks: RecordedClicks?, source: URL) -> ClickZoomState {
        guard let clicks else {
            return .noData
        }
        let targets = clipsToZoom(clicks: clicks.clicks, source: source).keys.compactMap(clip)
        guard !targets.isEmpty else {
            return .noClicks
        }
        let zoomable = targets.filter { ClickZoom.canZoom($0, canvas: canvasSize) }
        guard !zoomable.isEmpty else {
            return .turned
        }
        return zoomable.contains { $0.animation.hasKeyframes(.position) || $0.animation.hasKeyframes(.scale) } ? .alreadyZoomed : .ready
    }

    public func zoomingOnClicks(_ clicks: [RecordedClick], source: URL) -> Project? {
        var result = self
        var changed = false
        for (id, relative) in clipsToZoom(clicks: clicks, source: source) {
            guard let clip = clip(id) else {
                continue
            }
            let keys = ClickZoom.keys(for: relative, in: clip, canvas: canvasSize, visible: outputRect)
            guard !keys.isEmpty else {
                continue
            }
            for track in result.tracks.indices {
                for index in result.tracks[track].clips.indices where result.tracks[track].clips[index].id == id {
                    result.tracks[track].clips[index].animation.position = keys.position
                    result.tracks[track].clips[index].animation.scale = keys.scale
                    changed = true
                }
            }
        }
        return changed ? result : nil
    }
}
