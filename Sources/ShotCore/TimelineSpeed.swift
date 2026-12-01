import Foundation

public enum SectionSpeed {
    public static let choices: [Double] = [0.5, 1, 2, 4]

    public static func label(_ speed: Double) -> String {
        (speed.rounded() == speed ? "\(Int(speed))" : "\(speed)") + "×"
    }
}

public struct SpeedMark: Equatable, Sendable {
    public var range: Range<Double>
    public var speed: Double
}

extension Project {
    public var speedMarks: [SpeedMark] {
        var marks: [SpeedMark] = []
        for clip in main.clips where clip.speed != 1 {
            if let last = marks.last, last.speed == clip.speed, abs(last.range.upperBound - clip.start) <= Self.shortestClip {
                marks[marks.count - 1].range = last.range.lowerBound ..< clip.end
            } else {
                marks.append(SpeedMark(range: clip.start ..< clip.end, speed: clip.speed))
            }
        }
        return marks
    }

    public func speed(over range: Range<Double>) -> Double? {
        let speeds = Set(main.clips.filter { $0.end > range.lowerBound + Self.shortestClip && $0.start < range.upperBound - Self.shortestClip }.map(\.speed))
        return speeds.count == 1 ? speeds.first : nil
    }

    public func setting(speed: Double, over range: Range<Double>) -> (project: Project, range: Range<Double>)? {
        let from = max(0, range.lowerBound), to = min(duration, range.upperBound)
        guard speed > 0, to - from >= TrimRange.minimumLength else {
            return nil
        }
        if speed == self.speed(over: from ..< to) {
            return (self, from ..< to)
        }
        var result = self
        for track in result.tracks.indices {
            result.tracks[track].annotations = []
        }
        let everything = Array(result.tracks.indices)
        result.split(at: from, tracks: everything)
        result.split(at: to, tracks: everything)
        let tolerance = Self.shortestClip
        let followers = Set(result.main.clips.compactMap(\.linkedID))
        let old = result.main.clips.map { (id: $0.id, start: $0.start, end: $0.end) }
        for track in result.tracks.indices {
            for index in result.tracks[track].clips.indices {
                var clip = result.tracks[track].clips[index]
                guard clip.start >= from - tolerance, clip.end <= to + tolerance, clip.speed != speed else {
                    continue
                }
                clip.animation = clip.animation.scaled(by: clip.speed / speed)
                clip.speed = speed
                result.tracks[track].clips[index] = clip
            }
        }
        result.reflowMain()
        let spans = zip(old, result.main.clips).map { (old: $0.0.start ..< $0.0.end, new: $0.1.start ..< $0.1.end) }
        func moved(_ time: Double) -> Double {
            for span in spans where time < span.old.upperBound {
                let scale = (span.new.upperBound - span.new.lowerBound) / max(span.old.upperBound - span.old.lowerBound, .leastNonzeroMagnitude)
                return span.new.lowerBound + (time - span.old.lowerBound) * scale
            }
            return (spans.last?.new.upperBound ?? 0) + time - (spans.last?.old.upperBound ?? 0)
        }
        for track in 1 ..< max(1, result.tracks.count) {
            for index in result.tracks[track].clips.indices where !followers.contains(result.tracks[track].clips[index].id) {
                result.tracks[track].clips[index].start = moved(result.tracks[track].clips[index].start)
            }
        }
        for track in result.tracks.indices {
            result.tracks[track].annotations = tracks[track].annotations.map { note in
                var changed = note
                changed.start = moved(note.start)
                changed.duration = moved(note.end) - changed.start
                if changed.duration != note.duration, note.duration > 0 {
                    changed.animation = note.animation.scaled(by: changed.duration / note.duration)
                }
                return changed
            }
        }
        return result.duration >= TrimRange.minimumLength - 1e-9 ? (result, from ..< moved(to)) : nil
    }
}
