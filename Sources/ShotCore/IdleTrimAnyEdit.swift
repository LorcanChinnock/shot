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
            lead = min(firstClip.timeline(ofSource: first.start), firstClip.end, content?.lowerBound ?? .infinity)
        }
        var trail = 0.0
        if let last, last.end < lastClip.sourceEnd {
            let keptEnd = max(lastClip.timeline(ofSource: last.end), lastClip.start, content?.upperBound ?? 0, lead)
            trail = max(0, lastClip.end - keptEnd)
        }
        if lastClip.end - lead - trail < TrimRange.minimumLength {
            return IdleEnds(lead: 0, trail: 0)
        }
        return IdleEnds(lead: lead < IdleTrim.shortestSaving ? 0 : lead, trail: trail < IdleTrim.shortestSaving ? 0 : trail)
    }

    public func trimmingIdle(_ ends: IdleEnds) -> Project? {
        guard !ends.isEmpty, let videoEnd = main.clips.last?.end else {
            return nil
        }
        return removing(gaps: [0 ..< ends.lead, (videoEnd - ends.trail) ..< videoEnd].filter { $0.upperBound - $0.lowerBound > 0 })
    }

    private var addedContentSpan: ClosedRange<Double>? {
        let followers = Set(main.clips.compactMap(\.linkedID))
        let rippled = rippledTracks.map { tracks[$0] }
        let clips = rippled.dropFirst().flatMap(\.clips).filter { !followers.contains($0.id) }.map { $0.start ... $0.end }
        let annotations = rippled.flatMap(\.annotations).map { $0.start ... ($0.start + $0.duration) }
        let spans = clips + annotations
        guard let lower = spans.map(\.lowerBound).min(), let upper = spans.map(\.upperBound).max() else {
            return nil
        }
        return lower ... upper
    }
}
