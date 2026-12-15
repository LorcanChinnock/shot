import CoreGraphics
import Foundation
import Synchronization

final class RenderCache: Sendable {
    enum Key: Equatable, Sendable {
        case dimBlur(Backdrop, radius: CGFloat)
        case pixelate(Backdrop, rect: CGRect, scale: CGFloat)
        case blur(Backdrop, rect: CGRect, radius: CGFloat)
        case softSpotlight(SoftSpotlight)
        case softSpotlightMask([SoftSpotlight], area: CGRect)
        case edgeSample(SampledImage)
        case outlineMask(SampledImage, radius: CGFloat)
        case shadow(ShadowCaster, color: RGBA, unit: CGFloat)
    }

    typealias Value = (image: CGImage, frame: CGRect)

    private let entries = Mutex<[(key: Key, value: Value, used: Bool)]>([])

    func value(for key: Key, make: () -> Value?) -> Value? {
        let hit = entries.withLock { entries -> Value? in
            guard let index = entries.firstIndex(where: { $0.key == key }) else {
                return nil
            }
            entries[index].used = true
            return entries[index].value
        }
        if let hit {
            return hit
        }
        guard let value = make() else {
            return nil
        }
        entries.withLock { $0.append((key, value, true)) }
        return value
    }

    func sweep() {
        entries.withLock { entries in
            entries = entries.filter(\.used).map { ($0.key, $0.value, false) }
        }
    }

    func removeAll() {
        entries.withLock { $0.removeAll() }
    }

    var count: Int { entries.withLock { $0.count } }
}

struct Backdrop: Equatable, Sendable {
    let base: CGImage
    let below: [Annotation]
    let look: CaptureLook
    let area: CGRect

    init(_ base: CGImage, below: ArraySlice<Annotation>, around rect: CGRect, outset: CGFloat, look: CaptureLook = CaptureLook()) {
        let area = rect.insetBy(dx: -outset, dy: -outset).integral
        self.base = base
        self.below = Self.annotations(below.filter { !$0.isHidden }, reaching: area, base: base)
        self.look = look
        self.area = self.below.isEmpty && look.isPlain ? .zero : area
    }

    private static func annotations(_ annotations: [Annotation], reaching area: CGRect, base: CGImage) -> [Annotation] {
        var region = area
        var picked: [Annotation] = []
        for annotation in annotations.reversed() where annotation.drawnArea().intersects(region) {
            picked.append(annotation)
            if let reach = annotation.backdropReach(base: base) {
                region = region.union(annotation.drawnArea().intersection(region).insetBy(dx: -reach, dy: -reach))
            }
        }
        return picked.reversed()
    }

    func draw() -> (image: CGImage, origin: CGPoint) {
        guard area != .zero, let ctx = CGContext.bitmap(width: Int(area.width), height: Int(area.height), format: .matching(base)) else {
            return (base, .zero)
        }
        ctx.interpolationQuality = .high
        var doc = EditorDocument(base: base, annotations: below)
        doc.captureCornerRadius = look.cornerRadius
        doc.captureStyle = look.style
        AnnotationRenderer.renderLayers(doc, into: ctx, shadowBackground: look.background, canvas: area)
        guard let image = ctx.makeImage() else {
            return (base, .zero)
        }
        return (image, area.origin)
    }

    static func == (a: Self, b: Self) -> Bool {
        a.base === b.base && a.area == b.area && a.below == b.below && a.look == b.look
    }
}

struct CaptureLook: Equatable, Sendable {
    var cornerRadius: CGFloat = 0
    var style = ObjectStyle()
    var background: RGBA?

    var isPlain: Bool { cornerRadius == 0 && style.isEmpty }
}

struct SampledImage: Equatable, Sendable {
    let image: CGImage

    static func == (a: Self, b: Self) -> Bool {
        a.image === b.image
    }
}

enum ShadowCaster: Equatable, Sendable {
    case annotation(Annotation)
    case image(SampledImage, rect: CGRect, cornerRadius: CGFloat, style: ObjectStyle, turn: CGFloat)

    func relative(to origin: CGPoint) -> ShadowCaster {
        func snap(_ point: CGPoint) -> CGPoint {
            CGPoint(x: ((point.x - origin.x) * 64).rounded() / 64, y: ((point.y - origin.y) * 64).rounded() / 64)
        }
        switch self {
        case var .annotation(annotation):
            annotation.movePositions(snap)
            return .annotation(annotation)
        case let .image(image, rect, cornerRadius, style, turn):
            return .image(image, rect: CGRect(origin: snap(rect.origin), size: rect.size), cornerRadius: cornerRadius, style: style, turn: turn)
        }
    }
}

struct SoftSpotlight: Equatable, Sendable {
    let rect: CGRect
    let style: SpotlightStyle
    let cornerRadius: CGFloat?
}
