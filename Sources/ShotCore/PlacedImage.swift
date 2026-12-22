import CoreGraphics
import Foundation
import Synchronization

public final class AnnotationImage: Equatable, Codable, Sendable {
    public static let minSide: CGFloat = 8

    public let id: UUID
    public let image: CGImage
    public let animation: AnimatedPicture?
    private let transparency = Mutex<Bool?>(nil)
    private let lastCrop = Mutex<(crop: ImageCrop, image: CGImage)?>(nil)
    private let visibleArea = Mutex<CGRect??>(nil)
    static let visibleAreaSampleSide = 256

    public init(_ image: CGImage, id: UUID = UUID(), animation: AnimatedPicture? = nil) {
        self.id = id
        self.image = image
        self.animation = animation
    }

    public var hasTransparency: Bool {
        transparency.withLock { known in
            if let known {
                return known
            }
            let transparent = image.hasTransparentPixels
            known = transparent
            return transparent
        }
    }

    public var visiblePixels: CGRect? {
        visibleArea.withLock { known in
            if let known {
                return known
            }
            let found = findVisiblePixels()
            known = .some(found)
            return found
        }
    }

    private func findVisiblePixels() -> CGRect? {
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard hasTransparency else {
            return full
        }
        let sampleScale = min(1, CGFloat(Self.visibleAreaSampleSide) / CGFloat(max(image.width, image.height)))
        let sampleWidth = max(1, Int((CGFloat(image.width) * sampleScale).rounded(.up)))
        let sampleHeight = max(1, Int((CGFloat(image.height) * sampleScale).rounded(.up)))
        guard let ctx = CGContext.bitmap(width: sampleWidth, height: sampleHeight, format: .sRGB) else {
            return full
        }
        ctx.interpolationQuality = .low
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: sampleWidth, height: sampleHeight))
        guard let bitmap = ctx.makeBitmap() else {
            return full
        }
        guard let found = bitmap.visibleBounds else {
            return nil
        }
        let sampled = sampleScale < 1 ? found.insetBy(dx: -1, dy: -1) : found
        let toImageX = CGFloat(image.width) / CGFloat(sampleWidth), toImageY = CGFloat(image.height) / CGFloat(sampleHeight)
        let minX = (sampled.minX * toImageX).rounded(.down), minY = (sampled.minY * toImageY).rounded(.down)
        let maxX = (sampled.maxX * toImageX).rounded(.up), maxY = (sampled.maxY * toImageY).rounded(.up)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).intersection(full)
    }

    public func cropped(_ crop: ImageCrop?) -> CGImage {
        guard let crop, !crop.isEmpty else {
            return image
        }
        return lastCrop.withLock { last in
            if let last, last.crop == crop {
                return last.image
            }
            let cropped = image.cropping(to: crop.sourceRect(width: image.width, height: image.height)) ?? image
            last = (crop, cropped)
            return cropped
        }
    }

    public static func == (lhs: AnnotationImage, rhs: AnnotationImage) -> Bool {
        lhs.id == rhs.id
    }

    private enum CodingKeys: String, CodingKey {
        case id, png, gif, gifFraming
    }

    public func encode(to encoder: Encoder) throws {
        guard let png = ImageCodec.data(from: image, scale: 1) else {
            throw EncodingError.invalidValue(image, .init(codingPath: encoder.codingPath, debugDescription: "The image could not be encoded as PNG"))
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(png, forKey: .png)
        try container.encodeIfPresent(animation?.data, forKey: .gif)
        try container.encodeIfPresent(animation?.framing, forKey: .gifFraming)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        let png = try container.decode(Data.self, forKey: .png)
        guard let image = ImageCodec.image(from: png) else {
            throw DecodingError.dataCorruptedError(forKey: .png, in: container, debugDescription: "The image data could not be read")
        }
        self.image = image
        let framing = try container.decodeIfPresent(CGRect.self, forKey: .gifFraming)
        animation = try container.decodeIfPresent(Data.self, forKey: .gif).flatMap { AnimatedPicture(data: $0, framing: framing) }
    }
}
