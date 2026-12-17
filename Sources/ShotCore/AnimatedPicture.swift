import CoreGraphics
import Foundation
import ImageIO
import Synchronization
import UniformTypeIdentifiers

public final class AnimatedPicture: Sendable {
    public static let maxFileBytes = 20 * 1024 * 1024
    static let decodedBudgetBytes = 128 * 1024 * 1024
    static let largestFrameSide: CGFloat = 1024
    private static let shortestDelay = 0.02
    private static let fallbackDelay = 0.1
    private static let bytesPerPixel = 4

    public let data: Data
    public let framing: CGRect
    public let delays: [Double]
    public let duration: Double
    private let decoded = Mutex<[AnnotationImage]?>(nil)

    public init?(data: Data, framing: CGRect? = nil) {
        guard data.count <= Self.maxFileBytes, let source = Self.animatedSource(data),
              let first = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }
        self.data = data
        self.framing = framing ?? CGRect(x: 0, y: 0, width: first.width, height: first.height)
        delays = (0..<CGImageSourceGetCount(source)).map { Self.delay(of: source, at: $0) }
        duration = delays.reduce(0, +)
    }

    public static func isAnimatedGIF(_ data: Data) -> Bool {
        animatedSource(data) != nil
    }

    public static func isTooBig(_ data: Data) -> Bool {
        data.count > maxFileBytes && isAnimatedGIF(data)
    }

    static func squareFraming(of data: Data) -> CGRect? {
        guard let source = animatedSource(data) else {
            return nil
        }
        var seen = CGRect.null
        for index in 0..<CGImageSourceGetCount(source) {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil),
                  let canvas = CGContext.bitmap(width: image.width, height: image.height, format: .sRGB) else {
                return nil
            }
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            if let visible = canvas.makeBitmap()?.visibleBounds {
                seen = seen.union(visible)
            }
        }
        guard !seen.isNull else {
            return nil
        }
        let side = max(seen.width, seen.height)
        return CGRect(x: (seen.midX - side / 2).rounded(), y: (seen.midY - side / 2).rounded(), width: side, height: side)
    }

    private static func animatedSource(_ data: Data) -> CGImageSource? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == UTType.gif.identifier, CGImageSourceGetCount(source) > 1 else {
            return nil
        }
        return source
    }

    private static func delay(of source: CGImageSource, at index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let seconds = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double).flatMap { $0 > 0 ? $0 : nil }
            ?? gif?[kCGImagePropertyGIFDelayTime] as? Double ?? fallbackDelay
        return seconds < shortestDelay ? fallbackDelay : seconds
    }

    public func frameIndex(at time: Double) -> Int {
        var left = time.truncatingRemainder(dividingBy: duration)
        if left < 0 {
            left += duration
        }
        for (index, delay) in delays.enumerated() {
            if left < delay - 1e-6 {
                return index
            }
            left -= delay
        }
        return 0
    }

    func frame(at time: Double) -> AnnotationImage? {
        let index = frameIndex(at: time)
        let frames = decoded.withLock { known in
            if let known {
                return known
            }
            let frames = decodeFrames()
            known = frames
            return frames
        }
        return frames.indices.contains(index) ? frames[index] : nil
    }

    static func decodedScale(of size: CGSize, frames: Int) -> CGFloat {
        let pixels = size.width * size.height * CGFloat(max(frames, 1))
        let affordable = sqrt(CGFloat(decodedBudgetBytes / bytesPerPixel) / max(pixels, 1))
        return min(1, affordable, largestFrameSide / max(size.width, size.height, 1))
    }

    private func decodeFrames() -> [AnnotationImage] {
        guard let source = Self.animatedSource(data) else {
            return []
        }
        let scale = Self.decodedScale(of: framing.size, frames: delays.count)
        let width = max(1, Int((framing.width * scale).rounded())), height = max(1, Int((framing.height * scale).rounded()))
        var frames: [AnnotationImage] = []
        for index in delays.indices {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil),
                  let canvas = CGContext.bitmap(width: width, height: height, format: .sRGB) else {
                return []
            }
            canvas.interpolationQuality = .high
            let placed = CGRect(
                x: -framing.minX * scale, y: CGFloat(height) - (CGFloat(image.height) - framing.minY) * scale,
                width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale
            )
            canvas.draw(image, in: placed)
            guard let frame = canvas.makeImage() else {
                return []
            }
            frames.append(AnnotationImage(frame))
        }
        return frames
    }
}

extension AnnotationImage {
    public convenience init?(fileData data: Data) {
        guard let first = ImageCodec.image(from: data) else {
            return nil
        }
        self.init(first, animation: AnimatedPicture(data: data))
    }
}

extension Annotation {
    func showingFrame(after time: Double) -> Annotation {
        guard case let .image(picture, rect) = kind, let frame = picture.animation?.frame(at: time) else {
            return self
        }
        var copy = self
        copy.kind = .image(frame, rect: rect)
        return copy
    }
}
