import Foundation
import Synchronization

final class ClipShadowCache: Sendable {
    struct Key: Equatable, Sendable {
        var silhouette: CGRect
        var radius: CGFloat
        var blur: CGFloat
    }

    typealias Value = (mask: CGImage, frame: CGRect)

    private let capacity: Int
    private let entries = Mutex<[(key: Key, value: Value)]>([])

    init(capacity: Int = 12) {
        self.capacity = capacity
    }

    func mask(for key: Key, make: () -> Value?) -> Value? {
        let hit = entries.withLock { entries -> Value? in
            guard let index = entries.firstIndex(where: { $0.key == key }) else {
                return nil
            }
            let entry = entries.remove(at: index)
            entries.insert(entry, at: 0)
            return entry.value
        }
        if let hit {
            return hit
        }
        guard let value = make() else {
            return nil
        }
        entries.withLock { entries in
            entries.insert((key, value), at: 0)
            entries = Array(entries.prefix(capacity))
        }
        return value
    }

    var count: Int { entries.withLock { $0.count } }
}

final class ClipEdgeCache: Sendable {
    private let entries = Mutex<[UUID: (second: Int, color: RGBA?)]>([:])

    func color(of id: UUID, second: Int, read: () -> RGBA?) -> RGBA? {
        if let known = entries.withLock({ $0[id].flatMap { $0.second == second ? $0 : nil } }) {
            return known.color
        }
        let color = read()
        entries.withLock { $0[id] = (second, color) }
        return color
    }
}

enum ClipStyler {
    static let scaleSteps: CGFloat = 8
    static let liftSteps: CGFloat = 8
    static let shadowReachPerBlur: CGFloat = 1.5
    static let maskPixelsPerBlur: CGFloat = 8
    static let largestMaskSide: CGFloat = 4096

    static func steps(scale: CGFloat, lift: CGFloat) -> (scale: CGFloat, lift: CGFloat) {
        (exp2((log2(scale) * scaleSteps).rounded() / scaleSteps), 1 + ((lift - 1) * liftSteps).rounded() / liftSteps)
    }

    struct Look {
        var rect: CGRect
        var radius: CGFloat
        var borderWidth: CGFloat
        var silhouette: CGRect
        var silhouetteRadius: CGFloat

        init(_ clip: Clip, scale: CGFloat, fit: CGFloat) {
            rect = CGRect(x: 0, y: 0, width: clip.size.width * fit * scale, height: clip.size.height * fit * scale)
            radius = BoxShape.cornerRadius(clip.cornerRadius * scale, in: rect)
            let border = clip.style.border
            borderWidth = border.map { $0.kind == .hairline ? 1 : $0.width * scale } ?? 0
            if let border, border.castsShadow {
                silhouette = rect.insetBy(dx: -borderWidth, dy: -borderWidth)
                silhouetteRadius = radius > 0 ? radius + borderWidth : 0
            } else {
                silhouette = rect
                silhouetteRadius = radius
            }
        }
    }

    static func maskArea(_ key: ClipShadowCache.Key) -> (frame: CGRect, unit: CGFloat) {
        let reach = (key.blur * shadowReachPerBlur).rounded(.up)
        let frame = key.silhouette.insetBy(dx: -reach, dy: -reach)
        return (frame, min(1, maskPixelsPerBlur / max(key.blur, 1), largestMaskSide / max(frame.width, frame.height, 1)))
    }
}

import CoreImage
import CoreImage.CIFilterBuiltins

extension ClipStyler {
    static func composite(
        _ picture: CIImage, of clip: Clip, frame: CIImage, time: Double, placement: CGAffineTransform, fit: CGFloat, lift: Double,
        over image: CIImage, shadows: ClipShadowCache, edges: ClipEdgeCache, context: CIContext
    ) -> CIImage {
        let scale = CGFloat(clip.transform.scale), opacity = CGFloat(min(max(clip.transform.opacity, 0), 1))
        guard scale > 0, fit > 0 else {
            return image
        }
        let needsEdge = clip.style.border?.kind == .hairline || clip.style.shadow?.tint == .object
        let edge = needsEdge ? edges.color(of: clip.id, second: Int(time.rounded(.down))) { edgeColor(of: frame, context: context) } : nil
        let look = Look(clip, scale: scale, fit: fit)
        let toCanvas = CGAffineTransform(scaleX: 1 / (fit * scale), y: 1 / (fit * scale)).concatenating(placement)
        var body = picture
        if look.radius > 0 {
            let mask = roundedRect(look.rect, radius: look.radius).transformed(by: toCanvas)
            body = body.applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: mask])
        }
        if let border = clip.style.border {
            let overlap: CGFloat = border.kind == .solid ? 0.5 : 0
            let color = border.kind == .hairline ? Border.hairlineColor(edge: edge ?? RGBA(0, 0, 0)) : border.paint
            let outer = roundedRect(
                look.rect.insetBy(dx: -look.borderWidth, dy: -look.borderWidth),
                radius: look.radius > 0 ? look.radius + look.borderWidth : 0,
                color: CIColor(red: color.r, green: color.g, blue: color.b, alpha: color.a)
            )
            let inner = roundedRect(look.rect.insetBy(dx: overlap, dy: overlap), radius: max(0, look.radius - overlap))
            let ring = outer.applyingFilter("CISourceOutCompositing", parameters: [kCIInputBackgroundImageKey: inner]).transformed(by: toCanvas)
            body = border.castsShadow ? body.composited(over: ring) : ring.composited(over: body)
        }
        if opacity < 1 {
            body = body.applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: opacity)])
        }
        guard let shadow = clip.style.shadow, opacity > 0,
              let cast = Self.shadow(shadow, of: clip, edge: edge, scale: scale, fit: fit, lift: CGFloat(lift), placement: placement, opacity: opacity, shadows: shadows, context: context)
        else {
            return body.composited(over: image)
        }
        return body.composited(over: cast.composited(over: image))
    }

    private static func shadow(
        _ shadow: Shadow, of clip: Clip, edge: RGBA?, scale: CGFloat, fit: CGFloat, lift: CGFloat, placement: CGAffineTransform, opacity: CGFloat,
        shadows: ClipShadowCache, context: CIContext
    ) -> CIImage? {
        let (stepped, lifted) = steps(scale: scale, lift: lift)
        let caster = Look(clip, scale: stepped, fit: fit)
        var blurred = shadow, shown = shadow
        blurred.elevation *= stepped * lifted
        shown.elevation *= scale * lift
        let toCanvas = CGAffineTransform(scaleX: 1 / (fit * stepped), y: 1 / (fit * stepped)).concatenating(placement)
        let color = shadow.color(background: nil, object: edge ?? RGBA(1, 1, 1))
        let alpha = shadow.opacity * opacity
        var result: CIImage?
        for (blur, offset) in zip(blurred.layers.map(\.blur), shown.layers.map(\.offset)) {
            let key = ClipShadowCache.Key(silhouette: caster.silhouette, radius: caster.silhouetteRadius, blur: blur)
            guard let mask = shadows.mask(for: key, make: { blurredMask(key, context: context) }) else {
                continue
            }
            let layer = CIImage(cgImage: mask.mask)
                .transformed(by: CGAffineTransform(scaleX: mask.frame.width / CGFloat(mask.mask.width), y: mask.frame.height / CGFloat(mask.mask.height))
                    .concatenating(CGAffineTransform(translationX: mask.frame.minX, y: mask.frame.minY))
                    .concatenating(toCanvas)
                    .concatenating(CGAffineTransform(translationX: 0, y: -offset)))
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                    "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                    "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                    "inputAVector": CIVector(x: alpha, y: 0, z: 0, w: 0),
                    "inputBiasVector": CIVector(x: color.r, y: color.g, z: color.b, w: 0),
                ])
            result = result.map { layer.composited(over: $0) } ?? layer
        }
        return result
    }

    private static func blurredMask(_ key: ClipShadowCache.Key, context: CIContext) -> ClipShadowCache.Value? {
        let (frame, unit) = maskArea(key)
        let toPixels = CGAffineTransform(scaleX: unit, y: unit)
        let pixels = frame.applying(toPixels).integral
        let shape = roundedRect(key.silhouette.applying(toPixels), radius: key.radius * unit)
            .applyingGaussianBlur(sigma: Double(key.blur * unit / 2))
            .composited(over: CIImage(color: .black).cropped(to: pixels))
        guard pixels.width >= 1, pixels.height >= 1,
              let mask = context.createCGImage(shape, from: pixels, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
        else {
            return nil
        }
        return (mask, CGRect(x: pixels.minX / unit, y: pixels.minY / unit, width: pixels.width / unit, height: pixels.height / unit))
    }

    static func edgeColor(of frame: CIImage, context: CIContext) -> RGBA? {
        let outer = frame.extent
        guard !outer.isInfinite, outer.width >= 1, outer.height >= 1 else {
            return nil
        }
        let depth = max(1, min(outer.width, outer.height) / 8)
        let inner = outer.insetBy(dx: depth, dy: depth)
        func average(_ rect: CGRect) -> [Float] {
            var pixel = [Float](repeating: 0, count: 4)
            guard !rect.isEmpty else {
                return pixel
            }
            let filter = CIFilter.areaAverage()
            filter.inputImage = frame
            filter.extent = rect
            if let output = filter.outputImage {
                context.render(output, toBitmap: &pixel, rowBytes: 4 * MemoryLayout<Float>.size, bounds: output.extent, format: .RGBAf, colorSpace: nil)
            }
            return pixel
        }
        let all = average(outer), middle = average(inner)
        let outerArea = outer.width * outer.height, innerArea = inner.isEmpty ? 0 : inner.width * inner.height
        let ring = outerArea - innerArea
        func channel(_ index: Int) -> CGFloat {
            (CGFloat(all[index]) * outerArea - CGFloat(middle[index]) * innerArea) / ring
        }
        let alpha = channel(3)
        guard ring > 0, alpha > 0.001 else {
            return nil
        }
        return RGBA(min(max(channel(0) / alpha, 0), 1), min(max(channel(1) / alpha, 0), 1), min(max(channel(2) / alpha, 0), 1))
    }

    private static func roundedRect(_ rect: CGRect, radius: CGFloat, color: CIColor = .white) -> CIImage {
        let generator = CIFilter.roundedRectangleGenerator()
        generator.extent = rect
        generator.radius = Float(radius)
        generator.color = color
        return generator.outputImage ?? CIImage.empty()
    }
}
