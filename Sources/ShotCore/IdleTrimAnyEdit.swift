import Foundation

extension Project {
    public struct IdleEnds: Equatable, Sendable {
        public var lead: Double
        public var trail: Double

        public var isEmpty: Bool { lead < IdleTrim.shortestSaving && trail < IdleTrim.shortestSaving }
    }

    public func idleEnds(firstClipKeeps first: TrimRange?, lastClipKeeps last: TrimRange?) -> IdleEnds {
        guard let firstClip = main.clips.first, let lastClip = main.clips.last else {
            return IdleEnds(lead: 0, trail: 0)
        }
        let content = addedContentSpan
        var lead = 0.0
        if let first, first.start > firstClip.sourceStart {
            lead = min(firstClip.start + first.start - firstClip.sourceStart, firstClip.end, content?.lowerBound ?? .infinity)
        }
        var trail = 0.0
        if let last, last.end < lastClip.sourceEnd {
            let keptEnd = max(lastClip.end - (lastClip.sourceEnd - last.end), lastClip.start, content?.upperBound ?? 0, lead)
            trail = max(0, duration - keptEnd)
        }
        if duration - lead - trail < TrimRange.minimumLength {
            return IdleEnds(lead: 0, trail: 0)
        }
        return IdleEnds(lead: lead < IdleTrim.shortestSaving ? 0 : lead, trail: trail < IdleTrim.shortestSaving ? 0 : trail)
    }

    public func trimmingIdle(_ ends: IdleEnds) -> Project? {
        guard !ends.isEmpty, var result = deleting(range: (duration - ends.trail)..<duration)?.deleting(range: 0..<ends.lead) else {
            return nil
        }
        let followers = Set(result.main.clips.compactMap(\.linkedID))
        for track in result.tracks.indices {
            for index in result.tracks[track].annotations.indices {
                result.tracks[track].annotations[index].start -= ends.lead
            }
            guard track > 0 else {
                continue
            }
            for index in result.tracks[track].clips.indices where !followers.contains(result.tracks[track].clips[index].id) {
                result.tracks[track].clips[index].start -= ends.lead
            }
        }
        return result
    }

    private var addedContentSpan: ClosedRange<Double>? {
        let followers = Set(main.clips.compactMap(\.linkedID))
        let clips = tracks.dropFirst().flatMap(\.clips).filter { !followers.contains($0.id) }.map { $0.start ... $0.end }
        let annotations = tracks.flatMap(\.annotations).map { $0.start ... ($0.start + $0.duration) }
        let spans = clips + annotations
        guard let lower = spans.map(\.lowerBound).min(), let upper = spans.map(\.upperBound).max() else {
            return nil
        }
        return lower ... upper
    }
}
