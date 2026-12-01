import Foundation

public struct VolumeSchedule: Equatable, Sendable {
    public struct Ramp: Equatable, Sendable {
        public var start: Double
        public var end: Double
        public var from: Double
        public var to: Double
    }

    public static let step = 0.1

    public var initial: Double
    public var ramps: [Ramp]
}

extension Clip {
    public func volumeSchedule(ducking: VoiceoverDucking.Envelope? = nil) -> VolumeSchedule {
        let keyframes = animation.volume
        func volume(at local: Double) -> Double {
            Keyframes.value(keyframes, at: local, base: self.volume) * (ducking?.gain(at: start + local) ?? 1)
        }
        var times: Set<Double> = [0, length]
        for time in keyframes.map(\.time) + (ducking?.breakpoints(in: start..<end).map { $0 - start } ?? []) where time > 0 && time < length {
            times.insert(time)
        }
        let ordered = times.sorted()
        let shaped = keyframes.first.flatMap { first in keyframes.last.map { first.time...$0.time } }
        var ramps: [VolumeSchedule.Ramp] = []
        for (a, b) in zip(ordered, ordered.dropFirst()) where b - a > 1e-9 {
            let curved = shaped.map { a >= $0.lowerBound - 1e-9 && b <= $0.upperBound + 1e-9 } ?? false
            let steps = curved ? max(1, Int(((b - a) / VolumeSchedule.step).rounded(.up))) : 1
            for step in 0..<steps {
                let from = a + (b - a) * Double(step) / Double(steps)
                let to = a + (b - a) * Double(step + 1) / Double(steps)
                let before = volume(at: from), after = volume(at: to)
                if abs(before - after) > 1e-6 {
                    ramps.append(VolumeSchedule.Ramp(start: start + from, end: start + to, from: before, to: after))
                }
            }
        }
        return VolumeSchedule(initial: volume(at: 0), ramps: ramps)
    }
}
