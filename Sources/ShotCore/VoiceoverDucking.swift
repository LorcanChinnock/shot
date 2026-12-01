import Foundation

public enum VoiceoverDucking {
    public static let defaultDrop = 0.7
    public static let dropRange = 0.0...1.0
    public static let fade = 0.25

    public struct Envelope: Equatable, Sendable {
        public struct Point: Equatable, Sendable {
            public var time: Double
            public var gain: Double
        }

        public var points: [Point]

        public func gain(at time: Double) -> Double {
            guard let first = points.first, let last = points.last, time > first.time, time < last.time else {
                return 1
            }
            guard let index = points.lastIndex(where: { $0.time <= time }) else {
                return 1
            }
            let from = points[index], to = points[index + 1]
            guard to.time > from.time else {
                return to.gain
            }
            return from.gain + (to.gain - from.gain) * (time - from.time) / (to.time - from.time)
        }

        public func breakpoints(in range: Range<Double>) -> [Double] {
            points.map(\.time).filter { $0 > range.lowerBound && $0 < range.upperBound }
        }
    }

    public static func spans(of voiceovers: [Range<Double>], fade: Double = fade) -> [Range<Double>] {
        var merged: [Range<Double>] = []
        for span in voiceovers.filter({ $0.upperBound > $0.lowerBound }).sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = merged.last, span.lowerBound - last.upperBound < 2 * fade {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, span.upperBound)
            } else {
                merged.append(span)
            }
        }
        return merged
    }

    public static func envelope(over voiceovers: [Range<Double>], drop: Double, fade: Double = fade) -> Envelope? {
        let level = 1 - min(max(drop, dropRange.lowerBound), dropRange.upperBound)
        guard level < 1 else {
            return nil
        }
        let points = spans(of: voiceovers, fade: fade).flatMap { span in
            [
                Envelope.Point(time: span.lowerBound - fade, gain: 1),
                Envelope.Point(time: span.lowerBound, gain: level),
                Envelope.Point(time: span.upperBound, gain: level),
                Envelope.Point(time: span.upperBound + fade, gain: 1)
            ]
        }
        return points.isEmpty ? nil : Envelope(points: points)
    }
}

extension Project {
    public var voiceoverDrop: Double {
        get { duckDrop ?? VoiceoverDucking.defaultDrop }
        set {
            let clamped = min(max(newValue, VoiceoverDucking.dropRange.lowerBound), VoiceoverDucking.dropRange.upperBound)
            duckDrop = clamped == VoiceoverDucking.defaultDrop ? nil : clamped
        }
    }

    public var voiceoverDuck: VoiceoverDucking.Envelope? {
        guard let index = voiceoverTrackIndex, !tracks[index].isMuted else {
            return nil
        }
        return VoiceoverDucking.envelope(over: tracks[index].clips.map { $0.start..<$0.end }, drop: voiceoverDrop)
    }

    public func isVoiceoverClip(_ id: UUID) -> Bool {
        voiceoverTrackIndex.map { tracks[$0].clips.contains { $0.id == id } } ?? false
    }
}
