import Foundation

public struct Bitmap: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public var scale: CGFloat
    public let pixels: Data

    public var bytesPerRow: Int { width * 4 }

    public init?(width: Int, height: Int, scale: CGFloat = 1, pixels: Data) {
        guard width > 0, height > 0, pixels.count == width * height * 4 else {
            return nil
        }
        self.width = width
        self.height = height
        self.scale = scale
        self.pixels = pixels
    }

    public subscript(x: Int, y: Int) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        precondition(x >= 0 && x < width && y >= 0 && y < height)
        let i = pixels.startIndex + y * bytesPerRow + x * 4
        return (pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3])
    }
}

extension Bitmap {
    public var visibleBounds: CGRect? {
        pixels.withUnsafeBytes { bytes -> CGRect? in
            func visible(_ x: Int, _ y: Int) -> Bool { bytes[y * bytesPerRow + x * 4 + 3] != 0 }
            func hasVisible(row y: Int) -> Bool { (0..<width).contains { visible($0, y) } }
            guard let top = (0..<height).first(where: hasVisible), let bottom = (top..<height).last(where: hasVisible) else {
                return nil
            }
            var left = width, right = -1
            for y in top...bottom {
                if let x = (0..<left).first(where: { visible($0, y) }) {
                    left = x
                }
                if let x = (right + 1..<width).last(where: { visible($0, y) }) {
                    right = x
                }
            }
            return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
        }
    }
}
