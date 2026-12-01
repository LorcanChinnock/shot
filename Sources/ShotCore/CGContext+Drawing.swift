import CoreGraphics
import CoreText

public enum BitmapFormat {
    case grey
    case sRGB
    case matching(CGImage)
}

let placeholderImage: CGImage = CGContext.bitmap(width: 1, height: 1, format: .sRGB)!.makeImage()!

extension CGContext {
    public static func bitmap(width: Int, height: Int, format: BitmapFormat) -> CGContext? {
        let space: CGColorSpace, alpha: CGImageAlphaInfo
        switch format {
        case .grey:
            (space, alpha) = (CGColorSpaceCreateDeviceGray(), .none)
        case .sRGB:
            (space, alpha) = (CGColorSpace(name: CGColorSpace.sRGB)!, .premultipliedLast)
        case let .matching(image):
            (space, alpha) = (image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, .premultipliedLast)
        }
        return CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: alpha.rawValue)
    }

    var pixelScale: CGFloat {
        hypot(ctm.a, ctm.b)
    }

    func setShadow(offset: CGSize, blur: CGFloat, color: RGBA) {
        setShadow(offset: offset.applying(ctm), blur: blur * pixelScale, color: color.cgColor)
    }

    func fill(_ path: CGPath) {
        addPath(path)
        fillPath()
    }

    func stroke(_ path: CGPath) {
        addPath(path)
        strokePath()
    }

    func clip(to path: CGPath) {
        addPath(path)
        clip()
    }

    func draw(_ line: CoreTextLine, at position: CGPoint, outlined: Bool) {
        textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        textPosition = position
        if outlined {
            setTextDrawingMode(.stroke)
        }
        CTLineDraw(line.line, self)
        if outlined {
            setTextDrawingMode(.fill)
        }
    }

    func makeBitmap() -> Bitmap? {
        makeImage().flatMap { Bitmap($0) }
    }
}
