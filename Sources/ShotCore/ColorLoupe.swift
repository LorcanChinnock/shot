import CoreGraphics

public enum ColorLoupe {
    public static let side: CGFloat = 120
    public static let gap: CGFloat = 10
    static let margin: CGFloat = 8

    public static func cell(side: CGFloat) -> CGFloat {
        max(1, (side / CGFloat(Loupe.cells)).rounded())
    }

    public static func layout(pointer: CGPoint, side: CGFloat, outset: CGFloat, label: CGSize, hint: CGSize, in bounds: CGRect) -> (loupe: CGRect, label: CGRect, hint: CGRect) {
        let loupe = CGRect(x: (pointer.x - side / 2).rounded(), y: (pointer.y - side / 2).rounded(), width: side, height: side)
        let below = loupe.minY - outset - gap
        let stack = label.height + gap + hint.height
        let fitsBelow = below - stack >= bounds.minY + margin
        let labelY = fitsBelow ? below - label.height : loupe.maxY + outset + gap + hint.height + gap
        let hintY = fitsBelow ? labelY - gap - hint.height : loupe.maxY + outset + gap
        func centred(_ size: CGSize, y: CGFloat) -> CGRect {
            let room = bounds.insetBy(dx: margin, dy: 0)
            var x = (pointer.x - size.width / 2).rounded()
            x = min(max(x, room.minX), room.maxX - size.width)
            return CGRect(x: x, y: y, width: size.width, height: size.height)
        }
        return (loupe, centred(label, y: labelY), centred(hint, y: hintY))
    }
}

public enum PixelColor {
    public static func sRGB(of image: CGImage, x: Int, y: Int) -> RGBA? {
        guard x >= 0, y >= 0, x < image.width, y < image.height,
              let pixel = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        var bytes = [UInt8](repeating: 0, count: 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .none
            context.setBlendMode(.copy)
            context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drawn else {
            return nil
        }
        let alpha = CGFloat(bytes[3]) / 255
        guard alpha > 0 else {
            return RGBA(0, 0, 0, 0)
        }
        func channel(_ value: UInt8) -> CGFloat { min(CGFloat(value) / 255 / alpha, 1) }
        return RGBA(channel(bytes[0]), channel(bytes[1]), channel(bytes[2]), alpha)
    }
}
