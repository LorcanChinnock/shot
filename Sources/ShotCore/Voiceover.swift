import Foundation

public enum VoiceoverPhase: Equatable, Sendable {
    case idle
    case countingDown(Int)
    case recording(from: Double)

    public static let countdownSeconds = 3
    public static let shortestTake = 0.25

    public var isActive: Bool { self != .idle }

    public var isRecording: Bool {
        if case .recording = self { true } else { false }
    }

    public static let endTolerance = 0.1

    public static func pauseEndsTake(playhead: Double, duration: Double, canPlay: Bool) -> Bool {
        !canPlay || playhead >= duration - endTolerance
    }
}

extension Project {
    public func showingLiveTake(from start: Double, to playhead: Double) -> Project {
        var result = self
        guard let index = voiceoverTrackIndex else {
            var track = Track(kind: .audio)
            track.isVoiceover = true
            result.tracks.append(track)
            return result
        }
        if playhead > start {
            result.tracks[index].clips = Self.clearing(start..<playhead, from: tracks[index].clips)
        }
        return result
    }

    public var voiceoverTrackIndex: Int? {
        tracks.firstIndex { $0.kind == .audio && $0.isVoiceover }
    }

    public func addingVoiceover(source: URL, duration: Double, at start: Double, id: UUID = UUID()) -> (project: Project, clip: UUID)? {
        let start = max(0, start)
        let end = min(start + duration, self.duration)
        guard end - start >= VoiceoverPhase.shortestTake else {
            return nil
        }
        var result = self
        let take = Clip(id: id, source: source, sourceDuration: duration, sourceEnd: end - start, start: start)
        if let index = voiceoverTrackIndex {
            result.tracks[index].clips = Self.clearing(start..<end, from: result.tracks[index].clips) + [take]
            result.tracks[index].clips.sort { $0.start < $1.start }
        } else {
            var track = Track(kind: .audio, clips: [take])
            track.isVoiceover = true
            result.tracks.append(track)
        }
        return (result, take.id)
    }

    private static func clearing(_ range: Range<Double>, from clips: [Clip]) -> [Clip] {
        clips.flatMap { clip -> [Clip] in
            guard clip.start < range.upperBound, clip.end > range.lowerBound else {
                return [clip]
            }
            var kept: [Clip] = []
            if range.lowerBound - clip.start >= shortestClip {
                var left = clip
                left.sourceEnd = clip.sourceStart + (range.lowerBound - clip.start)
                left.animation = clip.animation.splitting(at: range.lowerBound - clip.start).before
                kept.append(left)
            }
            if clip.end - range.upperBound >= shortestClip {
                var right = clip
                right.id = kept.isEmpty ? clip.id : UUID()
                right.sourceStart = clip.sourceStart + (range.upperBound - clip.start)
                right.start = range.upperBound
                right.animation = clip.animation.splitting(at: range.upperBound - clip.start).after
                kept.append(right)
            }
            return kept
        }
    }
}

public enum VoiceWaveform {
    public static let growIn = 0.12

    public static func level(of peak: WaveformPeak) -> Double {
        AudioLevel.meter(rms: max(peak.max, -peak.min))
    }

    public static func grown(age: Double) -> Double {
        let progress = min(1, max(0, age / growIn))
        return 1 - (1 - progress) * (1 - progress)
    }

    public static func bars(of waveform: Waveform, every slot: Double, through end: Double) -> [WaveformPeak] {
        guard slot > 0, waveform.duration > 0 else {
            return []
        }
        let count = Int(min(end, waveform.duration) / slot)
        return (0..<count).compactMap { index in
            waveform.peaks(in: Double(index) * slot..<Double(index + 1) * slot, count: 1).first
        }
    }
}
