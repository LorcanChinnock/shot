import CoreGraphics
import Foundation

public struct EdgeAnimation: Codable, Equatable, Sendable {
    public enum Preset: String, Codable, CaseIterable, Sendable {
        case fade, pop, slide, zoom, wipe, drawOn

        public var needsStroke: Bool { self == .drawOn }

        public var takesSide: Bool { self == .slide || self == .wipe }
    }

    public enum Side: String, Codable, CaseIterable, Sendable {
        case left, right, top, bottom
    }

    public static let lengths = 0.1...3.0
    public static let defaultLength = 0.5

    public var preset: Preset
    public var length: Double
    public var side: Side

    public init(preset: Preset, length: Double = EdgeAnimation.defaultLength, side: Side = .left) {
        self.preset = preset
        self.length = length
        self.side = side
    }
}

public enum AnimationEdge: CaseIterable, Sendable {
    case entrance, exit

    public var title: String {
        switch self {
        case .entrance: String(localized: "In", comment: "Video editor Inspector: the heading for how a clip or annotation appears.")
        case .exit: String(localized: "Out", comment: "Video editor Inspector: the heading for how a clip or annotation leaves.")
        }
    }
}

extension EdgeAnimation.Preset {
    public var title: String {
        switch self {
        case .fade: String(localized: "Fade", comment: "Video editor: an in or out animation that fades the object.")
        case .pop: String(localized: "Pop", comment: "Video editor: an in or out animation where the object grows with a little bounce.")
        case .slide: String(localized: "Slide", comment: "Video editor: an in or out animation where the object moves in from a side.")
        case .zoom: String(localized: "Zoom")
        case .wipe: String(localized: "Wipe", comment: "Video editor: an in or out animation that uncovers the object from one side.")
        case .drawOn: String(localized: "Draw On")
        }
    }
}

extension EdgeAnimation.Side {
    public var title: String {
        switch self {
        case .left: String(localized: "Left", comment: "Video editor: the side an in or out animation comes from or goes to.")
        case .right: String(localized: "Right", comment: "Video editor: the side an in or out animation comes from or goes to.")
        case .top: String(localized: "Top", comment: "Video editor: the side an in or out animation comes from or goes to.")
        case .bottom: String(localized: "Bottom", comment: "Video editor: the side an in or out animation comes from or goes to.")
        }
    }
}

public struct EdgeWedge: Equatable, Sendable {
    public static let handleReach: CGFloat = 8
    public static let handleDepth: CGFloat = 10

    public var edge: AnimationEdge
    public var length: Double
    public var outerX: CGFloat
    public var handleX: CGFloat

    public static func grabbed(among wedges: [EdgeWedge], at x: CGFloat, belowTop depth: CGFloat) -> AnimationEdge? {
        guard depth >= -handleDepth, depth <= handleDepth else {
            return nil
        }
        let near = wedges.filter { abs($0.handleX - x) <= handleReach }
        guard near.count > 1 else {
            return near.first?.edge
        }
        if abs(near[0].handleX - near[1].handleX) < 1 {
            return x < near[0].handleX ? .entrance : .exit
        }
        return near.min { abs($0.handleX - x) < abs($1.handleX - x) }?.edge
    }
}

public struct EdgePreview: Equatable, Sendable {
    static let leadBeforeLeaving = 0.3

    public var plays: Range<Double>
    public var rest: Double
}

public struct EdgeState: Equatable, Sendable {
    public struct Wipe: Equatable, Sendable {
        public var side: EdgeAnimation.Side
        public var shown: Double
    }

    public var opacity = 1.0
    public var scale = 1.0
    public var offset = CGSize.zero
    public var reveal = 1.0
    public var lift = 1.0
    public var wipe: Wipe?

    public static let rest = EdgeState()
}

extension EdgeState {
    private static let popStartScale = 0.2
    private static let popFadeShare = 0.3
    private static let slideDistance = 0.35
    private static let slideFadeShare = 0.6
    private static let zoomExtraScale = 0.5

    init(_ animation: EdgeAnimation, progress: Double, on edge: AnimationEdge, canvas: CGSize) {
        self.init()
        let p = min(max(progress, 0), 1)
        let settling = Easing.easeOut.progress(p)
        let rising = edge == .entrance ? 1 + sin(.pi * p) : 1
        switch animation.preset {
        case .fade:
            opacity = settling
        case .pop:
            let growth = edge == .entrance ? Easing.spring.progress(p) : settling
            scale = Self.popStartScale + (1 - Self.popStartScale) * growth
            opacity = edge == .entrance ? Easing.easeOut.progress(p / Self.popFadeShare) : settling
            lift = rising
        case .slide:
            let away = Self.slideDistance * (1 - settling)
            offset = switch animation.side {
            case .left: CGSize(width: -canvas.width * away, height: 0)
            case .right: CGSize(width: canvas.width * away, height: 0)
            case .top: CGSize(width: 0, height: -canvas.height * away)
            case .bottom: CGSize(width: 0, height: canvas.height * away)
            }
            opacity = Easing.easeOut.progress(p / Self.slideFadeShare)
            lift = rising
        case .zoom:
            scale = 1 + Self.zoomExtraScale * (1 - settling)
            opacity = settling
        case .wipe:
            wipe = Wipe(side: animation.side, shown: Easing.easeInOut.progress(p))
        case .drawOn:
            reveal = Easing.easeInOut.progress(p)
            opacity = p > 0 ? 1 : 0
        }
    }
}

extension EdgeState.Wipe {
    private static let beyondAnyCanvas: CGFloat = 100_000

    func region(of bounds: CGRect) -> CGRect {
        let reach = Self.beyondAnyCanvas
        var region = bounds.insetBy(dx: -reach, dy: -reach)
        let width = bounds.width * shown, height = bounds.height * shown
        switch side {
        case .left:
            region.size.width = reach + width
        case .right:
            region.origin.x = bounds.maxX - width
            region.size.width = width + reach
        case .top:
            region.size.height = reach + height
        case .bottom:
            region.origin.y = bounds.maxY - height
            region.size.height = height + reach
        }
        return region
    }
}

public protocol EdgeAnimated {
    var entrance: EdgeAnimation? { get set }
    var exit: EdgeAnimation? { get set }
    var start: Double { get }
    var end: Double { get }
    var takesEdgeAnimations: Bool { get }
}

extension EdgeAnimated {
    public var shownEdgeLengths: (entrance: Double, exit: Double) {
        let first = entrance?.length ?? 0, last = exit?.length ?? 0
        let span = end - start
        let fit = first + last > span ? span / (first + last) : 1
        return (first * fit, last * fit)
    }

    public var animatesAtItsEnds: Bool { takesEdgeAnimations && (entrance != nil || exit != nil) }

    public func edgeState(atTimeline time: Double, canvas: CGSize) -> EdgeState {
        let shown = shownEdgeLengths
        guard takesEdgeAnimations else {
            return .rest
        }
        if let entrance, time - start < shown.entrance {
            return EdgeState(entrance, progress: (time - start) / shown.entrance, on: .entrance, canvas: canvas)
        }
        if let exit, end - time < shown.exit {
            return EdgeState(exit, progress: (end - time) / shown.exit, on: .exit, canvas: canvas)
        }
        return .rest
    }

    subscript(edge edge: AnimationEdge) -> EdgeAnimation? {
        get {
            switch edge {
            case .entrance: entrance
            case .exit: exit
            }
        }
        set {
            switch edge {
            case .entrance: entrance = newValue
            case .exit: exit = newValue
            }
        }
    }
}

extension Clip: EdgeAnimated {
    public var takesEdgeAnimations: Bool { true }
}

extension AnnotationClip: EdgeAnimated {
    public var takesEdgeAnimations: Bool { !annotation.hidesWhatIsUnderIt }
}

extension Annotation {
    var hidesWhatIsUnderIt: Bool {
        switch kind {
        case .pixelate, .blur: true
        case .arrow, .line, .shape, .highlight, .spotlight, .text, .counter, .note, .freehand, .marker, .image: false
        }
    }
}

extension Project {
    public func edgeAnimation(_ edge: AnimationEdge, ofClip id: UUID) -> EdgeAnimation? {
        clip(id)?[edge: edge] ?? annotationClip(id)?[edge: edge]
    }

    public func edgePresets(forClip id: UUID) -> [EdgeAnimation.Preset] {
        if clip(id) != nil {
            let isSound = tracks.contains { $0.kind == .audio && $0.clips.contains { $0.id == id } }
            return isSound ? [] : EdgeAnimation.Preset.allCases.filter { !$0.needsStroke }
        }
        guard let note = annotationClip(id), note.takesEdgeAnimations else {
            return []
        }
        return EdgeAnimation.Preset.allCases.filter { !$0.needsStroke || note.annotation.canReveal }
    }

    public func setting(_ animation: EdgeAnimation?, on edge: AnimationEdge, ofClip id: UUID) -> Project? {
        if let animation, !edgePresets(forClip: id).contains(animation.preset) {
            return nil
        }
        func changed<Item: EdgeAnimated>(_ item: Item) -> Item {
            var result = item
            guard var animation else {
                result[edge: edge] = nil
                return result
            }
            let other = item[edge: edge == .entrance ? .exit : .entrance]?.length ?? 0
            let longest = max(EdgeAnimation.lengths.lowerBound, min(EdgeAnimation.lengths.upperBound, item.end - item.start - other))
            animation.length = min(max(animation.length, EdgeAnimation.lengths.lowerBound), longest)
            result[edge: edge] = animation
            return result
        }
        if let clip = clip(id) {
            return replacing(clip: changed(clip))
        }
        return annotationClip(id).map { replacing(annotationClip: changed($0)) }
    }

    public static let edgeLengthStep = 1.0 / 30

    public func edgeWedges(ofClip id: UUID, pointsPerSecond: CGFloat) -> [EdgeWedge] {
        func wedges<Item: EdgeAnimated>(_ item: Item) -> [EdgeWedge] {
            guard item.takesEdgeAnimations else {
                return []
            }
            let shown = item.shownEdgeLengths
            var result: [EdgeWedge] = []
            if item.entrance != nil {
                result.append(EdgeWedge(edge: .entrance, length: shown.entrance, outerX: CGFloat(item.start) * pointsPerSecond, handleX: CGFloat(item.start + shown.entrance) * pointsPerSecond))
            }
            if item.exit != nil {
                result.append(EdgeWedge(edge: .exit, length: shown.exit, outerX: CGFloat(item.end) * pointsPerSecond, handleX: CGFloat(item.end - shown.exit) * pointsPerSecond))
            }
            return result
        }
        return clip(id).map { wedges($0) } ?? annotationClip(id).map { wedges($0) } ?? []
    }

    public func draggingEdge(_ edge: AnimationEdge, ofClip id: UUID, toTimeline time: Double) -> Project? {
        func dragged<Item: EdgeAnimated>(_ item: Item) -> (fitted: Item, animation: EdgeAnimation)? {
            guard item.takesEdgeAnimations, var animation = item[edge: edge] else {
                return nil
            }
            let shown = item.shownEdgeLengths
            var fitted = item
            fitted.entrance?.length = shown.entrance
            fitted.exit?.length = shown.exit
            let reach = edge == .entrance ? time - item.start : item.end - time
            animation.length = (reach / Self.edgeLengthStep).rounded() * Self.edgeLengthStep
            return (fitted, animation)
        }
        if let clip = clip(id), let change = dragged(clip) {
            return replacing(clip: change.fitted).setting(change.animation, on: edge, ofClip: id)
        }
        if let note = annotationClip(id), let change = dragged(note) {
            return replacing(annotationClip: change.fitted).setting(change.animation, on: edge, ofClip: id)
        }
        return nil
    }

    public func edgePreview(_ edge: AnimationEdge, ofClip id: UUID) -> EdgePreview? {
        func preview<Item: EdgeAnimated>(_ item: Item) -> EdgePreview? {
            guard item.takesEdgeAnimations, item[edge: edge] != nil else {
                return nil
            }
            let lengths = item.shownEdgeLengths
            switch edge {
            case .entrance:
                let landed = item.start + lengths.entrance
                return EdgePreview(plays: item.start..<landed, rest: landed)
            case .exit:
                let leaving = item.end - lengths.exit
                return EdgePreview(plays: max(item.start, leaving - EdgePreview.leadBeforeLeaving)..<item.end, rest: leaving)
            }
        }
        return clip(id).flatMap { preview($0) } ?? annotationClip(id).flatMap { preview($0) }
    }

    func keepingEdges(of before: Project, onTracks indices: [Int], movedBy moved: (Double) -> Double) -> Project {
        var result = self
        for index in indices {
            guard before.tracks.indices.contains(index),
                  let track = result.tracks.firstIndex(where: { $0.id == before.tracks[index].id }) else {
                continue
            }
            for original in before.tracks[index].clips where original.animatesAtItsEnds {
                let start = moved(original.start), end = moved(original.end)
                guard end - start > Self.shortestClip else {
                    continue
                }
                for piece in result.tracks[track].clips.indices where result.tracks[track].clips[piece].source == original.source {
                    if let entrance = original.entrance, abs(result.tracks[track].clips[piece].start - start) < Self.shortestClip {
                        result.tracks[track].clips[piece].entrance = entrance
                    }
                    if let exit = original.exit, abs(result.tracks[track].clips[piece].end - end) < Self.shortestClip {
                        result.tracks[track].clips[piece].exit = exit
                    }
                }
            }
        }
        return result
    }
}
