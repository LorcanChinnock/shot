import CoreGraphics
import Foundation

public enum ImageCodec {
    public static func downscaled(_ image: CGImage, scale: CGFloat) -> CGImage {
        guard scale > 1 else {
            return image
        }
        let width = Int((CGFloat(image.width) / scale).rounded()), height = Int((CGFloat(image.height) / scale).rounded())
        guard let canvas = CGContext.bitmap(width: width, height: height, format: .matching(image)) else {
            return image
        }
        canvas.interpolationQuality = .high
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return canvas.makeImage() ?? image
    }
}

public enum ImageTrim {
    public static func trimTransparentEdges(_ image: CGImage) -> CGImage {
        let width = image.width, height = image.height
        guard let canvas = CGContext.bitmap(width: width, height: height, format: .sRGB) else {
            return image
        }
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let bounds = canvas.makeBitmap()?.visibleBounds else {
            return image
        }
        return image.cropping(to: bounds) ?? image
    }
}
