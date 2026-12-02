import Foundation

public enum IdleTrim {
    static let changeThreshold = 0.0075
    static let padding = 0.4
    static let speechLevel: Float = 0.06
    static let speechLength = 0.25
    static let speechGap = 0.3
    static let shortestSaving = 0.3

    public static func range(differences: [Double], times: [Double], audio: [WaveformPeak] = [], duration: Double) -> TrimRange? {
        let count = min(differences.count, times.count)
        let changes = (1 ..< max(1, count)).filter { differences[$0] > changeThreshold }
        var spans: [ClosedRange<Double>] = []
        if let first = changes.first, let last = changes.last {
            spans.append(times[first - 1] ... times[last])
        }
        if let speech = speech(in: audio) {
            spans.append(speech)
        }
        guard let start = spans.map(\.lowerBound).min(), let end = spans.map(\.upperBound).max() else {
            return nil
        }
        let from = max(0, start - padding), to = min(duration, end + padding)
        return TrimRange(start: from >= shortestSaving ? from : 0, end: duration - to >= shortestSaving ? to : duration, duration: duration)
    }

    public static func tightening(_ current: TrimRange, to found: TrimRange) -> TrimRange? {
        let start = max(current.start, found.start), end = min(current.end, found.end)
        guard end - start >= TrimRange.minimumLength, start > current.start || end < current.end else {
            return nil
        }
        return TrimRange(start: start, end: end, duration: current.end)
    }

    static func speech(in peaks: [WaveformPeak]) -> ClosedRange<Double>? {
        let runs = speechRuns(in: peaks)
        guard let first = runs.first, let last = runs.last else {
            return nil
        }
        return first.lowerBound ... last.upperBound
    }

    static func speechRuns(in peaks: some Collection<WaveformPeak>, from offset: Double = 0, shortest: Double = speechLength) -> [ClosedRange<Double>] {
        let step = 1 / Double(Waveform.peaksPerSecond)
        var runs: [ClosedRange<Double>] = []
        for (index, peak) in peaks.enumerated() where max(-peak.min, peak.max) >= speechLevel {
            let time = offset + Double(index) * step
            if let last = runs.last, time - last.upperBound <= speechGap {
                runs[runs.count - 1] = last.lowerBound ... time + step
            } else {
                runs.append(time ... time + step)
            }
        }
        return runs.filter { $0.upperBound - $0.lowerBound >= shortest }
    }
}
