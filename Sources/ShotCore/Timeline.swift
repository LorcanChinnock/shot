import CoreGraphics
import Foundation

public struct ClipTransform: Equatable, Hashable, Codable, Sendable {
    public var offset: CGSize
    public var scale: Double
    public var rotation: Double
    public var opacity: Double

    public static let identity = ClipTransform()

    public init(offset: CGSize = .zero, scale: Double = 1, rotation: Double = 0, opacity: Double = 1) {
        self.offset = offset
        self.scale = scale
        self.rotation = rotation
        self.opacity = opacity
    }
}

public struct Clip: Equatable, Codable, Sendable, Identifiable {
    public var id: UUID
    public var source: URL
    public var sourceDuration: Double
    public var sourceStart: Double
    public var sourceEnd: Double
    public var start: Double
    public var linkedID: UUID?
    public var size: CGSize
    public var transform: ClipTransform
    public var volume: Double
    public var animation: ClipAnimation
    public var entrance: EdgeAnimation?
    public var exit: EdgeAnimation?
    public var speed: Double {
        get { rate ?? 1 }
        set { rate = newValue == 1 ? nil : newValue }
    }
    private var rate: Double?
    public var style: ObjectStyle {
        get { objectStyle ?? ObjectStyle() }
        set { objectStyle = newValue.isEmpty ? nil : newValue }
    }
    private var objectStyle: ObjectStyle?
    public var cornerRadius: CGFloat {
        get { radius ?? 0 }
        set { radius = newValue > 0 ? newValue : nil }
    }
    private var radius: CGFloat?
    public var isStyled: Bool { cornerRadius > 0 || !style.isEmpty }
    public var crop: ImageCrop? {
        get { pictureCrop }
        set { pictureCrop = newValue?.isEmpty == false ? newValue : nil }
    }
    private var pictureCrop: ImageCrop?

    public init(id: UUID = UUID(), source: URL, sourceDuration: Double, sourceStart: Double = 0, sourceEnd: Double? = nil, start: Double = 0, linkedID: UUID? = nil, size: CGSize = .zero, transform: ClipTransform = .identity, volume: Double = 1, animation: ClipAnimation = ClipAnimation()) {
        self.id = id
        self.source = source
        self.sourceDuration = sourceDuration
        self.sourceStart = sourceStart
        self.sourceEnd = sourceEnd ?? sourceDuration
        self.start = start
        self.linkedID = linkedID
        self.size = size
        self.transform = transform
        self.volume = volume
        self.animation = animation
    }

    public var propertyValues: PropertyValues {
        PropertyValues(position: transform.offset, scale: transform.scale, rotation: transform.rotation, opacity: transform.opacity, volume: volume)
    }

    public func values(atTimeline time: Double) -> PropertyValues {
        animation.values(at: time - start, base: propertyValues)
    }

    public func transform(atTimeline time: Double) -> ClipTransform {
        let values = values(atTimeline: time)
        return ClipTransform(offset: values.position, scale: values.scale, rotation: values.rotation, opacity: values.opacity)
    }

    public var sourceLength: Double { sourceEnd - sourceStart }
    public var length: Double { sourceLength / speed }
    public var end: Double { start + length }

    public func sourceTime(atTimeline time: Double) -> Double {
        sourceStart + (time - start) * speed
    }

    public func timeline(ofSource time: Double) -> Double {
        start + (time - sourceStart) / speed
    }
}

public struct AnnotationClip: Equatable, Codable, Sendable, Identifiable {
    public static let defaultDuration: Double = 3

    public var id: UUID
    public var annotation: Annotation
    public var start: Double
    public var duration: Double
    public var transform: ClipTransform
    public var reveal: Double
    public var animation: ClipAnimation
    public var entrance: EdgeAnimation?
    public var exit: EdgeAnimation?
    public var playedBeforeStart: Double {
        get { played ?? 0 }
        set { played = abs(newValue) > 1e-9 ? newValue : nil }
    }
    private var played: Double?

    public init(id: UUID = UUID(), annotation: Annotation, start: Double, duration: Double, transform: ClipTransform = .identity, reveal: Double = 1, animation: ClipAnimation = ClipAnimation()) {
        self.id = id
        self.annotation = annotation
        self.start = start
        self.duration = duration
        self.transform = transform
        self.reveal = reveal
        self.animation = animation
    }

    public var end: Double { start + duration }

    public var propertyValues: PropertyValues {
        PropertyValues(position: transform.offset, scale: transform.scale, rotation: transform.rotation, opacity: transform.opacity, reveal: reveal)
    }

    public func values(atTimeline time: Double) -> PropertyValues {
        animation.values(at: time - start, base: propertyValues)
    }
}

public struct Track: Equatable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case video, audio, overlay
    }

    public var id: UUID
    public var kind: Kind
    public var clips: [Clip]
    public var annotations: [AnnotationClip]
    public var isLocked: Bool
    public var isHidden: Bool
    public var isMuted: Bool
    public var isVoiceover: Bool {
        get { voiceover ?? false }
        set { voiceover = newValue ? true : nil }
    }
    private var voiceover: Bool?
    public var isCaptions: Bool {
        get { captions ?? false }
        set { captions = newValue ? true : nil }
    }
    private var captions: Bool?

    public init(id: UUID = UUID(), kind: Kind, clips: [Clip] = [], annotations: [AnnotationClip] = [], isLocked: Bool = false, isHidden: Bool = false, isMuted: Bool = false) {
        self.id = id
        self.kind = kind
        self.clips = clips
        self.annotations = annotations
        self.isLocked = isLocked
        self.isHidden = isHidden
        self.isMuted = isMuted
    }
}

public struct Project: Equatable, Codable, Sendable {
    public static let shortestClip = CutList.shortestSection

    public var canvasSize: CGSize
    public var tracks: [Track]
    public var frameCrop: CGRect?
    var duckDrop: Double?

    public var outputRect: CGRect { VideoFrameCrop.outputRect(crop: frameCrop, canvas: canvasSize) }

    public init(source: URL, duration: Double, canvasSize: CGSize, hasAudio: Bool) {
        self.canvasSize = canvasSize
        var video = Clip(source: source, sourceDuration: duration, size: canvasSize)
        var tracks = [Track(kind: .video, clips: [video])]
        if hasAudio {
            let audio = Clip(source: source, sourceDuration: duration, linkedID: video.id)
            video.linkedID = audio.id
            tracks[0].clips = [video]
            tracks.append(Track(kind: .audio, clips: [audio]))
        }
        self.tracks = tracks
    }

    public var main: Track { tracks[0] }

    public var duration: Double {
        max(tracks.lazy.flatMap(\.clips).map(\.end).max() ?? 0, tracks.lazy.flatMap(\.annotations).map(\.end).max() ?? 0)
    }

    public func splitting(at time: Double) -> Project? {
        var split = self
        let trackIndices = tracks.indices.filter { !tracks[$0].isLocked }
        return split.split(at: time, tracks: trackIndices) ? split : nil
    }

    public func deleting(range: Range<Double>) -> Project? {
        guard range.lowerBound < range.upperBound else {
            return self
        }
        var result = self
        let followers = Set(main.clips.compactMap(\.linkedID))
        let affected = result.tracks.indices.filter { $0 == 0 || result.tracks[$0].clips.contains { followers.contains($0.id) } }
        result.split(at: range.lowerBound, tracks: affected)
        result.split(at: range.upperBound, tracks: affected)
        let touched = Set(result.main.clips.flatMap { [$0.id] + [$0.linkedID].compactMap(\.self) })
        for index in affected {
            result.tracks[index].clips.removeAll { touched.contains($0.id) && $0.start >= range.lowerBound - Self.shortestClip && $0.end <= range.upperBound + Self.shortestClip }
        }
        result.reflowMain()
        return result.duration >= TrimRange.minimumLength - 1e-9 ? result : nil
    }

    public func deleting(clip id: UUID) -> Project? {
        if annotationClip(id) != nil {
            return deletingAnnotation(id)
        }
        if let clip = main.clips.first(where: { $0.id == id }) {
            return removing(gaps: [clip.start..<clip.end])
        }
        let followers = Set(main.clips.compactMap(\.linkedID))
        guard let clip = tracks.lazy.flatMap(\.clips).first(where: { $0.id == id }), !followers.contains(id) else {
            return nil
        }
        var result = self
        let removed = Set([id, clip.linkedID].compactMap(\.self))
        for index in result.tracks.indices {
            result.tracks[index].clips.removeAll { removed.contains($0.id) }
        }
        result.tracks = result.tracks.enumerated().filter { $0.offset == 0 || !$0.element.isEmpty }.map(\.element)
        return result
    }

    public func removingClips(from sources: Set<URL>) -> Project? {
        var result = self
        while let clip = result.tracks.lazy.flatMap(\.clips).first(where: { sources.contains($0.source) }) {
            guard let removed = result.deleting(clip: clip.id) else {
                return nil
            }
            result = removed
        }
        return result
    }

    public func mainClip(at time: Double) -> Clip? {
        main.clips.first { time >= $0.start && time < $0.end } ?? main.clips.last { abs(time - $0.end) <= Self.shortestClip }
    }

    public func snapPoints(excluding ids: Set<UUID> = []) -> [Double] {
        let clips = tracks.flatMap(\.clips).filter { !ids.contains($0.id) }.flatMap { [$0.start, $0.end] }
        let annotations = tracks.flatMap(\.annotations).filter { !ids.contains($0.id) }.flatMap { [$0.start, $0.end] }
        return Array(Set(clips + annotations + [0])).sorted()
    }

    public var trimEdit: TrimEdit? {
        guard frameCrop == nil, let first = main.clips.first,
              main.clips.allSatisfy({ $0.source == first.source && $0.speed == 1 && $0.transform == .identity && $0.animation.isEmpty && !$0.animatesAtItsEnds && !$0.isStyled && $0.crop == nil }),
              tracks.allSatisfy({ !$0.isHidden && !$0.isMuted && $0.annotations.isEmpty }) else {
            return nil
        }
        var cuts = CutList()
        for (previous, next) in zip(main.clips, main.clips.dropFirst()) {
            guard next.sourceStart >= previous.sourceEnd else {
                return nil
            }
            cuts = cuts.adding(previous.sourceEnd..<next.sourceStart)
        }
        let followers = tracks.dropFirst().flatMap(\.clips)
        let partners = main.clips.compactMap(\.linkedID)
        guard tracks.count <= 2, partners.isEmpty || partners.count == main.clips.count, followers.map(\.id) == partners else {
            return nil
        }
        for (clip, follower) in zip(main.clips, followers) {
            guard follower.volume == 1, follower.speed == 1, follower.animation.isEmpty, follower.source == clip.source, [follower.sourceStart - clip.sourceStart, follower.sourceEnd - clip.sourceEnd, follower.start - clip.start].allSatisfy({ abs($0) < Self.shortestClip }) else {
                return nil
            }
        }
        let range = TrimRange(start: first.sourceStart, end: main.clips.last!.sourceEnd, duration: first.sourceDuration)
        return TrimEdit(source: first.source, range: range, cuts: cuts)
    }

    public func trimmingMain(to range: TrimRange) -> Project? {
        guard let current = trimEdit?.range, let first = main.clips.first, let last = main.clips.last else {
            return nil
        }
        func kept(_ time: Double, startingThere: Bool) -> Double {
            guard time > first.sourceStart, time < last.sourceEnd, !main.clips.contains(where: { $0.sourceStart <= time && time <= $0.sourceEnd }) else {
                return time
            }
            return startingThere
                ? main.clips.map(\.sourceStart).filter { $0 > time }.min() ?? time
                : main.clips.map(\.sourceEnd).filter { $0 < time }.max() ?? time
        }
        let start = kept(range.start, startingThere: true), end = kept(range.end, startingThere: false)
        let moved = start >= current.end
            ? trimmingMain(.end, toSource: end)?.trimmingMain(.start, toSource: start)
            : trimmingMain(.start, toSource: start)?.trimmingMain(.end, toSource: end)
        guard end - start >= TrimRange.minimumLength, let moved, let landed = moved.trimEdit?.range,
              abs(landed.start - start) < 0.01, abs(landed.end - end) < 0.01 else {
            return nil
        }
        return moved
    }

    public func trimmingMain(_ handle: TrimHandle, toSource time: Double) -> Project? {
        guard let first = main.clips.first, let last = main.clips.last else {
            return self
        }
        var result = self
        switch handle {
        case .start:
            let target = min(max(time, 0), isOneRecording ? last.sourceEnd - TrimRange.minimumLength : first.sourceEnd)
            if target >= first.sourceStart {
                return removing(gaps: [0..<(isOneRecording ? timelinePosition(ofSource: target) : first.timeline(ofSource: target))])
            }
            let grown = first.sourceStart - target
            result.tracks[0].clips[0].sourceStart = target
            result.tracks[0].clips[0].animation = first.animation.shifted(by: grown / first.speed)
            result.followingMain {
                $0.sourceStart = target
                $0.animation = $0.animation.shifted(by: grown / $0.speed)
            }
            result.shiftLanesAfterMain(by: grown / first.speed)
        case .end:
            let target = max(min(time, last.sourceDuration), isOneRecording ? first.sourceStart + TrimRange.minimumLength : last.sourceStart)
            if target <= last.sourceEnd {
                return removing(gaps: [(isOneRecording ? timelinePosition(ofSource: target) : last.timeline(ofSource: target))..<last.end])
            }
            result.tracks[0].clips[main.clips.count - 1].sourceEnd = target
            result.followingMain(of: last.id) { $0.sourceEnd = target }
        }
        result.reflowMain()
        return result
    }

    public func cutting(source selection: Range<Double>) -> Project? {
        deleting(range: timelinePosition(ofSource: selection.lowerBound)..<timelinePosition(ofSource: selection.upperBound))
    }

    private var isOneRecording: Bool {
        main.clips.dropFirst().allSatisfy { $0.source == main.clips[0].source }
    }

    public func timelinePosition(ofSource time: Double) -> Double {
        for clip in main.clips where clip.sourceEnd > time {
            return clip.timeline(ofSource: max(time, clip.sourceStart))
        }
        return main.clips.last?.end ?? 0
    }

    public func sourceTime(atTimeline time: Double) -> Double {
        guard let clip = mainClip(at: time) else {
            return time > 0 ? main.clips.last?.sourceEnd ?? 0 : main.clips.first?.sourceStart ?? 0
        }
        return min(clip.sourceEnd, clip.sourceTime(atTimeline: max(time, clip.start)))
    }

    @discardableResult
    mutating func split(at time: Double, tracks indices: [Int]) -> Bool {
        var rightHalves: [UUID: UUID] = [:]
        for track in indices {
            var annotations: [AnnotationClip] = []
            for clip in tracks[track].annotations {
                guard clip.start + Self.shortestClip < time, time < clip.end - Self.shortestClip else {
                    annotations.append(clip)
                    continue
                }
                var left = clip, right = clip
                right.id = UUID()
                left.duration = time - clip.start
                right.playedBeforeStart = clip.playedBeforeStart + left.duration
                left.exit = nil
                right.entrance = nil
                right.start = time
                right.duration = clip.end - time
                (left.animation, right.animation) = clip.animation.splitting(at: time - clip.start)
                rightHalves[clip.id] = right.id
                annotations += [left, right]
            }
            tracks[track].annotations = annotations
            var clips: [Clip] = []
            for clip in tracks[track].clips {
                guard clip.start + Self.shortestClip < time, time < clip.end - Self.shortestClip else {
                    clips.append(clip)
                    continue
                }
                var left = clip, right = clip
                right.id = UUID()
                rightHalves[clip.id] = right.id
                left.sourceEnd = clip.sourceTime(atTimeline: time)
                left.exit = nil
                right.entrance = nil
                right.sourceStart = left.sourceEnd
                right.start = time
                (left.animation, right.animation) = clip.animation.splitting(at: time - clip.start)
                clips += [left, right]
            }
            tracks[track].clips = clips
        }
        let rightIDs = Set(rightHalves.values)
        for track in indices {
            for index in tracks[track].clips.indices where rightIDs.contains(tracks[track].clips[index].id) {
                tracks[track].clips[index].linkedID = tracks[track].clips[index].linkedID.flatMap { rightHalves[$0] }
            }
        }
        return !rightHalves.isEmpty
    }

    mutating func reflowMain() {
        var cursor = 0.0
        var shifts: [UUID: Double] = [:]
        for index in tracks[0].clips.indices {
            let clip = tracks[0].clips[index]
            if let linked = clip.linkedID {
                shifts[linked] = cursor - clip.start
            }
            tracks[0].clips[index].start = cursor
            cursor += clip.length
        }
        for track in tracks.indices.dropFirst() {
            for index in tracks[track].clips.indices {
                if let shift = shifts[tracks[track].clips[index].id] {
                    tracks[track].clips[index].start += shift
                }
            }
        }
    }

    private mutating func followingMain(_ change: (inout Clip) -> Void) {
        followingMain(of: main.clips[0].id, change)
    }

    private mutating func followingMain(of id: UUID, _ change: (inout Clip) -> Void) {
        guard let linked = main.clips.first(where: { $0.id == id })?.linkedID else {
            return
        }
        for track in tracks.indices.dropFirst() {
            if let index = tracks[track].clips.firstIndex(where: { $0.id == linked }) {
                change(&tracks[track].clips[index])
            }
        }
    }
}

public struct TrimEdit: Equatable, Sendable {
    public let source: URL
    public let range: TrimRange
    public let cuts: CutList
}
