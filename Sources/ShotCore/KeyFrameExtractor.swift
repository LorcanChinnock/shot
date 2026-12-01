import CoreGraphics
import Foundation

public enum KeyFrameExtractor {
    static let sampleRate = 4.0
    static let maximumSamples = 1200
    static let thumbnailSize = (width: 64, height: 36)

    public static func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        guard a.count == b.count, !a.isEmpty else {
            return a.count == b.count ? 0 : 1
        }
        var total = 0
        for index in a.indices {
            total += abs(Int(a[index]) - Int(b[index]))
        }
        return Double(total) / Double(a.count) / 255
    }

    public static func differences(in url: URL, duration: Double) async throws -> (times: [Double], differences: [Double], actual: [Double]) {
        let samples = min(maximumSamples, max(2, Int(duration * sampleRate) + 1))
        let last = max(0, duration - 0.05)
        let times = (0 ..< samples).map { last * Double($0) / Double(samples - 1) }
        var thumbnails: [Double: [UInt8]] = [:]
        var actual: [Double: Double] = [:]
        try await AVVideoReader.readFrames(of: url, at: times, maxSize: CGSize(width: 160, height: 160), tolerance: last / Double(samples - 1) / 2) { frame in
            try Task.checkCancellation()
            if let (time, image) = try? frame.decoded.get() {
                thumbnails[frame.requestedTime] = gray(image)
                actual[frame.requestedTime] = time
            }
        }
        var differences = [0.0]
        for (previous, next) in zip(times, times.dropFirst()) {
            differences.append(thumbnails[previous].flatMap { a in thumbnails[next].map { difference(a, $0) } } ?? 0)
        }
        return (times, differences, times.map { actual[$0] ?? $0 })
    }

    public static func gray(_ image: CGImage) -> [UInt8] {
        let (width, height) = thumbnailSize
        guard let canvas = CGContext.bitmap(width: width, height: height, format: .grey) else {
            return [UInt8](repeating: 0, count: width * height)
        }
        canvas.interpolationQuality = .low
        canvas.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let bitmap = canvas.makeBitmap() else {
            return [UInt8](repeating: 0, count: width * height)
        }
        return stride(from: 0, to: bitmap.pixels.count, by: 4).map { bitmap.pixels[bitmap.pixels.startIndex + $0] }
    }
}
