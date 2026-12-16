import CoreImage
import Synchronization

public final class LiveAnnotations: Sendable {
    private struct State {
        var hidden: Set<UUID> = []
        var drawn: [AnnotationClip] = []
        var clipStyles: [UUID: ObjectStyle] = [:]
    }

    private let state = Mutex(State())

    public init() {}

    public func set(hidden: Set<UUID>, drawn: [AnnotationClip]) {
        state.withLock {
            $0.hidden = hidden
            $0.drawn = drawn
        }
    }

    public func set(style: ObjectStyle?, ofClip id: UUID) {
        state.withLock { $0.clipStyles[id] = style }
    }

    public func clear() {
        state.withLock { $0 = State() }
    }

    func snapshot() -> (hidden: Set<UUID>, drawn: [AnnotationClip], clipStyles: [UUID: ObjectStyle]) {
        state.withLock { ($0.hidden, $0.drawn, $0.clipStyles) }
    }
}

final class OverlayCache: @unchecked Sendable {
    private struct Entry {
        var canvas: CGSize
        var annotations: [Annotation]
        var overlay: CIImage
    }

    private let lock = NSLock()
    private let capacity: Int
    private var entries: [Entry] = []

    init(capacity: Int = 4) {
        self.capacity = capacity
    }

    func overlay(for annotations: [Annotation], canvas: CGSize, draw: () -> CIImage?) -> CIImage? {
        let hit = lock.withLock { () -> CIImage? in
            guard let index = entries.firstIndex(where: { $0.canvas == canvas && $0.annotations == annotations }) else {
                return nil
            }
            let entry = entries.remove(at: index)
            entries.insert(entry, at: 0)
            return entry.overlay
        }
        if let hit {
            return hit
        }
        guard let overlay = draw() else {
            return nil
        }
        lock.withLock {
            entries.insert(Entry(canvas: canvas, annotations: annotations, overlay: overlay), at: 0)
            entries = Array(entries.prefix(capacity))
        }
        return overlay
    }
}

extension AnnotationFrame {
    static func apply(_ items: [Item], to image: CIImage, canvas: CGRect, context: CIContext, cache: OverlayCache? = nil) -> CIImage {
        var result = image
        var batch: [Annotation] = []
        func flush() {
            if !batch.isEmpty {
                result = apply(batch, to: result, canvas: canvas, context: context, cache: cache)
                batch = []
            }
        }
        for item in items {
            if item.isPlain {
                batch.append(item.annotation)
                continue
            }
            flush()
            guard item.opacity > 0.001 else {
                continue
            }
            result = applySpecial(item, to: result, canvas: canvas, context: context, cache: cache)
        }
        flush()
        return result
    }

    private static func fade(_ image: CIImage, to opacity: Double) -> CIImage {
        image.applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(min(max(opacity, 0), 1)))])
    }

    private static func applySpecial(_ item: Item, to image: CIImage, canvas: CGRect, context: CIContext, cache: OverlayCache?) -> CIImage {
        if needsPicture(item.annotation) {
            let with = apply([item.annotation], to: image, canvas: canvas, context: context)
            return wiped(fade(with, to: item.opacity), by: item, canvas: canvas).composited(over: image)
        }
        var overlay = apply([item.annotation], to: CIImage(color: .clear).cropped(to: canvas), canvas: canvas, context: context, cache: cache)
        if abs(item.rotation) > 1e-6 {
            let bounds = item.annotation.bounds
            let center = CGPoint(x: bounds.midX, y: canvas.height - bounds.midY)
            let turn = CGAffineTransform(translationX: -center.x, y: -center.y)
                .concatenating(CGAffineTransform(rotationAngle: -item.rotation))
                .concatenating(CGAffineTransform(translationX: center.x, y: center.y))
            overlay = overlay.transformed(by: turn)
        }
        return wiped(fade(overlay, to: item.opacity), by: item, canvas: canvas).composited(over: image)
    }

    private static func wiped(_ layer: CIImage, by item: Item, canvas: CGRect) -> CIImage {
        guard let wipe = item.wipe else {
            return layer
        }
        let resting = item.annotation.bounds
        let turn = CGAffineTransform(translationX: resting.midX, y: resting.midY)
            .rotated(by: item.rotation)
            .translatedBy(x: -resting.midX, y: -resting.midY)
        return wipe.crop(layer, showing: item.annotation.paintedBounds.applying(turn), canvasHeight: canvas.height)
    }

    static func apply(_ annotations: [Annotation], to image: CIImage, canvas: CGRect, context: CIContext, cache: OverlayCache? = nil) -> CIImage {
        guard !annotations.isEmpty, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return image
        }
        if annotations.contains(where: needsPicture), let target = CGContext.bitmap(width: Int(canvas.width), height: Int(canvas.height), format: .sRGB),
           let picture = context.createCGImage(image, from: canvas, format: .RGBA8, colorSpace: space) {
            target.interpolationQuality = .high
            AnnotationRenderer.render(EditorDocument(base: picture, annotations: annotations), into: target)
            return target.makeImage().map { CIImage(cgImage: $0) } ?? image
        }
        let draw = { overlay(annotations, canvas: canvas) }
        guard let overlay = cache.map({ $0.overlay(for: annotations, canvas: canvas.size, draw: draw) }) ?? draw() else {
            return image
        }
        return overlay.composited(over: image)
    }

    private static func overlay(_ annotations: [Annotation], canvas: CGRect) -> CIImage? {
        guard let target = CGContext.bitmap(width: Int(canvas.width), height: Int(canvas.height), format: .sRGB) else {
            return nil
        }
        target.translateBy(x: 0, y: CGFloat(Int(canvas.height)))
        target.scaleBy(x: 1, y: -1)
        for annotation in annotations {
            AnnotationRenderer.draw(annotation, base: placeholderImage, in: target)
        }
        AnnotationRenderer.cache.sweep()
        return target.makeImage().map { CIImage(cgImage: $0) }
    }
}

extension EdgeState.Wipe {
    func crop(_ layer: CIImage, showing bounds: CGRect, canvasHeight: CGFloat) -> CIImage {
        let kept = region(of: bounds)
        return layer.cropped(to: CGRect(x: kept.minX, y: canvasHeight - kept.maxY, width: kept.width, height: kept.height))
    }
}
