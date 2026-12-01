import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension ImageCodec {
    static let windowShadowMarker = ImageMetadata.windowShadowComment

    static let projectNamespace = ImageMetadata.xmpNamespace
    static let projectPath = "shot:project"

    public static func data(from image: CGImage, scale: CGFloat, format: ImageFormat = .png, quality: Double = 0.9, windowShadow: Bool = false, projectID: String? = nil) -> Data? {
        let data = NSMutableData()
        let type = format == .png ? UTType.png : UTType.jpeg
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else {
            return nil
        }
        let dpi = 72 * scale
        var properties: [CFString: Any] = [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi]
        if format == .jpeg {
            properties[kCGImageDestinationLossyCompressionQuality] = quality
        }
        if windowShadow {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifUserComment: windowShadowMarker]
        }
        if let metadata = metadata(projectID: projectID) {
            CGImageDestinationAddImageAndMetadata(destination, image, metadata, properties as CFDictionary)
        } else {
            CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        }
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return data as Data
    }

    private static func metadata(projectID: String?) -> CGImageMetadata? {
        guard let projectID else {
            return nil
        }
        let metadata = CGImageMetadataCreateMutable()
        guard CGImageMetadataRegisterNamespaceForPrefix(metadata, projectNamespace as CFString, "shot" as CFString, nil),
              CGImageMetadataSetValueWithPath(metadata, nil, projectPath as CFString, projectID as CFString)
        else {
            return nil
        }
        return metadata
    }

    public static func projectID(ofFileAt url: URL) -> String? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil),
              let tag = CGImageMetadataCopyTagWithPath(metadata, nil, projectPath as CFString)
        else {
            return nil
        }
        return CGImageMetadataTagCopyValue(tag) as? String
    }

    public static func thumbnail(from data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    public static func previewJPEG(at url: URL, maxPixelSize: Int = 1568, maxBytes: Int = 1_000_000) -> Data? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        return previewJPEG(of: source, maxPixelSize: maxPixelSize, maxBytes: maxBytes)
    }

    public static func previewJPEG(of image: CGImage, maxPixelSize: Int = 1568, maxBytes: Int = 1_000_000) -> Data? {
        guard let png = data(from: image, scale: 1), let source = CGImageSourceCreateWithData(png as CFData, nil) else {
            return nil
        }
        return previewJPEG(of: source, maxPixelSize: maxPixelSize, maxBytes: maxBytes)
    }

    private static func previewJPEG(of source: CGImageSource, maxPixelSize: Int, maxBytes: Int) -> Data? {
        var size = maxPixelSize
        while size >= 16 {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: size,
            ]
            guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let ctx = CGContext(data: nil, width: thumbnail.width, height: thumbnail.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else {
                return nil
            }
            let bounds = CGRect(x: 0, y: 0, width: thumbnail.width, height: thumbnail.height)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fill(bounds)
            ctx.draw(thumbnail, in: bounds)
            guard let opaque = ctx.makeImage() else {
                return nil
            }
            for quality in [0.85, 0.7, 0.55, 0.4] {
                let data = NSMutableData()
                guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
                    return nil
                }
                CGImageDestinationAddImage(destination, opaque, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
                if CGImageDestinationFinalize(destination), data.length <= maxBytes {
                    return data as Data
                }
            }
            size = min(size, max(thumbnail.width, thumbnail.height)) / 2
        }
        return nil
    }

    public static func image(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    public static func image(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    public static func scale(of data: Data) -> CGFloat {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return 1
        }
        return scale(of: source)
    }

    public static func scale(ofFileAt url: URL) -> CGFloat {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return 1
        }
        return scale(of: source)
    }

    public static func hasWindowShadow(ofFileAt url: URL) -> Bool {
        CGImageSourceCreateWithURL(url as CFURL, nil).map(hasWindowShadow) ?? false
    }

    public static func hasWindowShadow(of data: Data) -> Bool {
        CGImageSourceCreateWithData(data as CFData, nil).map(hasWindowShadow) ?? false
    }

    private static func hasWindowShadow(_ source: CGImageSource) -> Bool {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        return exif?[kCGImagePropertyExifUserComment] as? String == windowShadowMarker
    }

    private static func scale(of source: CGImageSource) -> CGFloat {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let dpi = (properties?[kCGImagePropertyDPIWidth] as? NSNumber)?.doubleValue ?? 72
        return max(1, CGFloat(dpi) / 72)
    }
}
