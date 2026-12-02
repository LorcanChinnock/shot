import Foundation

extension Project {
    public func removing(gaps: [Range<Double>]) -> Project? {
        let gaps = CutList(gaps.filter { $0.lowerBound >= 0 }).cuts
        guard !gaps.isEmpty else {
            return self
        }
        var result = self
        for track in result.tracks.indices {
            result.tracks[track].annotations = []
        }
        let everything = Array(result.tracks.indices)
        for gap in gaps {
            result.split(at: gap.lowerBound, tracks: everything)
            result.split(at: gap.upperBound, tracks: everything)
        }
        let tolerance = Self.shortestClip
        for gap in gaps.reversed() {
            let length = gap.upperBound - gap.lowerBound
            let followers = Set(result.main.clips.compactMap(\.linkedID))
            for track in 1 ..< max(1, result.tracks.count) {
                result.tracks[track].clips.removeAll { !followers.contains($0.id) && $0.start >= gap.lowerBound - tolerance && $0.end <= gap.upperBound + tolerance }
            }
            guard var next = result.deleting(range: gap) else {
                return nil
            }
            for track in 1 ..< max(1, next.tracks.count) {
                for index in next.tracks[track].clips.indices {
                    let clip = next.tracks[track].clips[index]
                    if !followers.contains(clip.id), clip.start >= gap.upperBound - tolerance {
                        next.tracks[track].clips[index].start -= length
                    }
                }
            }
            result = next
        }
        for track in result.tracks.indices {
            result.tracks[track].annotations = tracks[track].annotations.compactMap { $0.closing(gaps: gaps) }
        }
        return result
    }
}

extension AnnotationClip {
    fileprivate func closing(gaps: [Range<Double>]) -> AnnotationClip? {
        func moved(_ time: Double) -> Double {
            time - gaps.reduce(0) { $0 + max(0, min(time, $1.upperBound) - $1.lowerBound) }
        }
        var result = self
        result.start = moved(start)
        result.duration = moved(end) - result.start
        if result.duration < duration, result.duration < Project.shortestClip {
            return nil
        }
        for gap in gaps.reversed() where start < gap.lowerBound && gap.lowerBound < end {
            result.animation = result.animation.cuttingOut((gap.lowerBound - start) ..< (min(gap.upperBound, end) - start))
        }
        if let gap = gaps.first(where: { $0.lowerBound <= start && start < $0.upperBound }) {
            result.animation = result.animation.splitting(at: gap.upperBound - start).after
        }
        return result
    }
}
