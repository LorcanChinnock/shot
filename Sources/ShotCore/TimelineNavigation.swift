import Foundation

public enum TimelineNavigation {
    public struct Target: Equatable, Sendable {
        public let id: UUID
        public let start: Double
    }

    static let tolerance = 0.001

    static func items(onTrack track: Int, in project: Project) -> [(id: UUID, start: Double, end: Double)] {
        guard project.tracks.indices.contains(track) else {
            return []
        }
        let lane = project.tracks[track]
        let items = lane.clips.map { (id: $0.id, start: $0.start, end: $0.end) } + lane.annotations.map { (id: $0.id, start: $0.start, end: $0.end) }
        return items.sorted { $0.start < $1.start }
    }

    public static func step(forward: Bool, onTrack track: Int, in project: Project, selected: UUID?, playhead: Double) -> Target? {
        let items = items(onTrack: track, in: project)
        if let selected, let index = items.firstIndex(where: { $0.id == selected }) {
            let next = index + (forward ? 1 : -1)
            return items.indices.contains(next) ? Target(id: items[next].id, start: items[next].start) : nil
        }
        let found = forward
            ? items.first { $0.start > playhead + tolerance }
            : items.last { $0.start < playhead - tolerance }
        return found.map { Target(id: $0.id, start: $0.start) }
    }

    public static func lane(down: Bool, from track: Int, in project: Project) -> Int? {
        let order = LaneLayout(project, top: 0).lanes.map(\.track)
        guard let index = order.firstIndex(of: track) else {
            return order.first
        }
        let next = index + (down ? 1 : -1)
        return order.indices.contains(next) ? order[next] : nil
    }

    public static func item(onTrack track: Int, at playhead: Double, in project: Project) -> Target? {
        items(onTrack: track, in: project).first { playhead >= $0.start - tolerance && playhead < $0.end }.map { Target(id: $0.id, start: $0.start) }
    }

    public static func marking(_ isStart: Bool, at time: Double, current: Range<Double>?, duration: Double) -> Range<Double>? {
        let time = TimelineSelection.clamped(time, to: duration)
        let lower: Double
        let upper: Double
        if isStart {
            lower = time
            upper = current.map(\.upperBound).flatMap { $0 > time ? $0 : nil } ?? duration
        } else {
            upper = time
            lower = current.map(\.lowerBound).flatMap { $0 < time ? $0 : nil } ?? 0
        }
        return lower < upper ? lower..<upper : nil
    }
}
