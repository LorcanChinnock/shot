import CoreGraphics

public enum WindowShadow {
    static let opaque: UInt8 = 250

    public static func body(of image: CGImage) -> CGRect? {
        let width = image.width, height = image.height
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else {
            return nil
        }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            let row = pixels + y * width * 4
            for x in 0..<width where row[x * 4 + 3] >= opaque {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else {
            return nil
        }
        let body = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        return body == CGRect(x: 0, y: 0, width: width, height: height) ? nil : body
    }
}
