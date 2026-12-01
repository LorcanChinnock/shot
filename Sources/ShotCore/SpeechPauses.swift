import Foundation

public enum SpeechPauses {
    public static let shortest = 1.0
    public static let breath = 0.15

    static func pauses(between runs: [ClosedRange<Double>]) -> [Range<Double>] {
        zip(runs, runs.dropFirst()).compactMap { before, after in
            after.lowerBound - before.upperBound >= shortest ? (before.upperBound + breath)..<(after.lowerBound - breath) : nil
        }
    }

    static func merged(_ runs: [ClosedRange<Double>], joiningWithin gap: Double = 1e-9) -> [ClosedRange<Double>] {
        var result: [ClosedRange<Double>] = []
        for run in runs.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = result.last, run.lowerBound <= last.upperBound + gap {
                result[result.count - 1] = last.lowerBound ... max(last.upperBound, run.upperBound)
            } else {
                result.append(run)
            }
        }
        return result
    }
}

extension Project {
    public func speechPauses(peaks: [URL: [WaveformPeak]]) -> [Range<Double>] {
        let perSecond = Double(Waveform.peaksPerSecond)
        var runs: [ClosedRange<Double>] = []
        for track in tracks where track.kind == .audio && !track.isMuted {
            for clip in track.clips where clip.volume > 0 {
                guard let all = peaks[clip.source] else {
                    continue
                }
                let first = max(0, Int((clip.sourceStart * perSecond).rounded(.down)))
                let last = min(all.count, Int((clip.sourceEnd * perSecond).rounded(.up)))
                guard first < last else {
                    continue
                }
                for run in IdleTrim.speechRuns(in: all[first ..< last], from: Double(first) / perSecond, shortest: 0) {
                    let from = max(run.lowerBound, clip.sourceStart), to = min(run.upperBound, clip.sourceEnd)
                    if to > from {
                        runs.append((clip.start + from - clip.sourceStart) ... (clip.start + to - clip.sourceStart))
                    }
                }
            }
        }
        let speech = SpeechPauses.merged(runs, joiningWithin: IdleTrim.speechGap).filter { $0.upperBound - $0.lowerBound >= IdleTrim.speechLength }
        return SpeechPauses.pauses(between: speech)
    }
}

public struct PausePreview: Equatable, Sendable {
    public let pauses: [Range<Double>]
    public private(set) var kept: Set<Int> = []

    public init(pauses: [Range<Double>]) {
        self.pauses = pauses
    }

    public var cuts: [Range<Double>] {
        pauses.enumerated().filter { !kept.contains($0.offset) }.map(\.element)
    }

    public var hasCuts: Bool { kept.count < pauses.count }

    public var savedLength: Double {
        cuts.reduce(0) { $0 + $1.upperBound - $1.lowerBound }
    }

    public func isKept(_ index: Int) -> Bool {
        kept.contains(index)
    }

    public func index(at time: Double, tolerance: Double = 0) -> Int? {
        pauses.firstIndex { $0.lowerBound - tolerance <= time && time <= $0.upperBound + tolerance }
    }

    public func toggling(_ index: Int) -> PausePreview {
        guard pauses.indices.contains(index) else {
            return self
        }
        var result = self
        if !result.kept.insert(index).inserted {
            result.kept.remove(index)
        }
        return result
    }
}
