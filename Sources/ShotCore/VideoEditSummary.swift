import Foundation

public struct VideoEditSummary: Equatable, Sendable {
    public enum Part: Equatable, Sendable {
        case trimmed
        case cuts(Int)
        case speedChanged
        case annotations(Int)
        case addedClips(Int)
        case cropped
    }

    public let parts: [Part]

    public init(project: Project, recording: URL) {
        let slack = Project.shortestClip
        let own = project.main.clips.filter { $0.source == recording }
        var parts: [Part] = []
        if let first = own.first, let last = own.last,
           first.sourceStart > slack || last.sourceEnd < last.sourceDuration - slack {
            parts.append(.trimmed)
        }
        let cuts = zip(own, own.dropFirst()).count { $1.sourceStart > $0.sourceEnd + slack }
        if cuts > 0 {
            parts.append(.cuts(cuts))
        }
        if own.contains(where: { $0.speed != 1 }) {
            parts.append(.speedChanged)
        }
        let annotations = project.tracks.reduce(0) { $0 + $1.annotations.count }
        if annotations > 0 {
            parts.append(.annotations(annotations))
        }
        var added = 0
        for track in project.tracks {
            for clip in track.clips where clip.source != recording {
                let isAddedVideosSound = track.kind == .audio && clip.linkedID != nil
                added += isAddedVideosSound ? 0 : 1
            }
        }
        if added > 0 {
            parts.append(.addedClips(added))
        }
        if project.frameCrop != nil {
            parts.append(.cropped)
        }
        self.parts = parts
    }
}
