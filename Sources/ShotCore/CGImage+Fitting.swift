import CoreGraphics

extension CGImage {
    public static let longestLayerSide = 16384

    public func fitting(longestSide: Int) -> CGImage? {
        let longest = max(width, height)
        guard longest > longestSide else {
            return self
        }
        let scale = CGFloat(longestSide) / CGFloat(longest)
        let size = CGSize(width: max(1, (CGFloat(width) * scale).rounded()), height: max(1, (CGFloat(height) * scale).rounded()))
        guard let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(self, in: CGRect(origin: .zero, size: size))
        return context.makeImage()
    }
}
