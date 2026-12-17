import Foundation

extension Project {
    public func removing(gaps: [Range<Double>]) -> Project? {
        let gaps = CutList(gaps.filter { $0.lowerBound >= 0 }).cuts
        guard !gaps.isEmpty else {
            return self
        }
        let free = rippledTracks
        var result = self
        for track in free {
            result.tracks[track].annotations = []
        }
        let linked = Set(main.clips.compactMap(\.linkedID))
        let splitting = tracks.indices.filter { free.contains($0) || tracks[$0].clips.contains { linked.contains($0.id) } }
        for gap in gaps {
            result.split(at: gap.lowerBound, tracks: splitting)
            result.split(at: gap.upperBound, tracks: splitting)
        }
        let tolerance = Self.shortestClip
        for gap in gaps.reversed() {
            let length = gap.upperBound - gap.lowerBound
            let followers = Set(result.main.clips.compactMap(\.linkedID))
            for track in free where track > 0 {
                result.tracks[track].clips.removeAll { !followers.contains($0.id) && $0.start >= gap.lowerBound - tolerance && $0.end <= gap.upperBound + tolerance }
            }
            guard var next = result.deleting(range: gap) else {
                return nil
            }
            for track in free where track > 0 {
                for index in next.tracks[track].clips.indices {
                    let clip = next.tracks[track].clips[index]
                    if !followers.contains(clip.id), clip.start >= gap.upperBound - tolerance {
                        next.tracks[track].clips[index].start -= length
                    }
                }
            }
            result = next
        }
        for track in free {
            result.tracks[track].annotations = tracks[track].annotations.compactMap { $0.closing(gaps: gaps) }
        }
        return result
            .keepingEdges(of: self, onTracks: free) { Self.time($0, closing: gaps) }
            .droppingLanesEmptied(from: self)
    }

    static func time(_ time: Double, closing gaps: [Range<Double>]) -> Double {
        time - gaps.reduce(0) { $0 + max(0, min(time, $1.upperBound) - $1.lowerBound) }
    }

    mutating func shiftLanesAfterMain(by delta: Double) {
        let followers = Set(main.clips.compactMap(\.linkedID))
        for track in rippledTracks {
            for index in tracks[track].annotations.indices {
                tracks[track].annotations[index].start += delta
            }
            guard track > 0 else {
                continue
            }
            for index in tracks[track].clips.indices where !followers.contains(tracks[track].clips[index].id) {
                tracks[track].clips[index].start += delta
            }
        }
    }

    var rippledTracks: [Int] {
        var free = Set(tracks.indices.filter { $0 == 0 || !tracks[$0].isLocked })
        while true {
            let partners = Set(free.flatMap { tracks[$0].clips.flatMap { [$0.id] + [$0.linkedID].compactMap(\.self) } })
            let joining = tracks.indices.filter { !free.contains($0) && tracks[$0].clips.contains { partners.contains($0.id) || $0.linkedID.map(partners.contains) == true } }
            guard !joining.isEmpty else {
                return free.sorted()
            }
            free.formUnion(joining)
        }
    }

    func droppingLanesEmptied(from before: Project) -> Project {
        let wasEmpty = Set(before.tracks.filter(\.isEmpty).map(\.id))
        var result = self
        result.tracks = tracks.enumerated().filter { $0.offset == 0 || !$0.element.isEmpty || wasEmpty.contains($0.element.id) }.map(\.element)
        return result
    }
}

extension AnnotationClip {
    fileprivate func closing(gaps: [Range<Double>]) -> AnnotationClip? {
        var result = self
        result.start = Project.time(start, closing: gaps)
        result.duration = Project.time(end, closing: gaps) - result.start
        if result.duration < duration, result.duration < Project.shortestClip {
            return nil
        }
        for gap in gaps.reversed() where start < gap.lowerBound && gap.lowerBound < end {
            result.animation = result.animation.cuttingOut((gap.lowerBound - start) ..< (min(gap.upperBound, end) - start))
        }
        if let gap = gaps.first(where: { $0.lowerBound <= start && start < $0.upperBound }) {
            result.animation = result.animation.splitting(at: gap.upperBound - start).after
            result.playedBeforeStart += min(gap.upperBound, end) - start
        }
        return result
    }
}
