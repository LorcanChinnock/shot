import CoreGraphics
import CoreVideo
import Foundation
import Vision
import os

private let log = Logger.shot("lift-subject")

public enum SubjectLift {
    public static func lift(_ image: CGImage) async throws -> CGImage? {
        try Task.checkCancellation()
        let lifted = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<CGImage?, Error>) in
            queue.async {
                continuation.resume(with: Result { try liftBlockingTheThread(image) })
            }
        }
        try Task.checkCancellation()
        return lifted
    }

    public static func masked(_ image: CGImage, alpha: [UInt8], width: Int, height: Int) -> CGImage? {
        guard image.width > 0, image.height > 0, width > 0, height > 0, alpha.count == width * height,
              let ctx = CGContext.bitmap(width: image.width, height: image.height, format: .sRGB), let data = ctx.data else {
            return nil
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = data.bindMemory(to: UInt8.self, capacity: ctx.bytesPerRow * image.height)
        var kept = false
        for y in 0..<image.height {
            let maskRow = min(height - 1, y * height / image.height) * width
            for x in 0..<image.width {
                let coverage = UInt16(alpha[maskRow + min(width - 1, x * width / image.width)])
                let offset = y * ctx.bytesPerRow + x * 4
                for channel in 0..<4 {
                    pixels[offset + channel] = UInt8((UInt16(pixels[offset + channel]) * coverage + 127) / 255)
                }
                kept = kept || pixels[offset + 3] > 0
            }
        }
        return kept ? ctx.makeImage() : nil
    }

    static func alpha(of mask: CVPixelBuffer) -> (values: [UInt8], width: Int, height: Int)? {
        guard CVPixelBufferGetPixelFormatType(mask) == kCVPixelFormatType_OneComponent32Float else {
            return nil
        }
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else {
            return nil
        }
        let width = CVPixelBufferGetWidth(mask), height = CVPixelBufferGetHeight(mask), stride = CVPixelBufferGetBytesPerRow(mask)
        var values = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            let row = (base + y * stride).assumingMemoryBound(to: Float32.self)
            for x in 0..<width {
                values[y * width + x] = UInt8((min(max(row[x], 0), 1) * 255).rounded())
            }
        }
        return (values, width, height)
    }

    private static let queue = DispatchQueue(label: "com.lorcanwashere.Shot.lift-subject", qos: .userInitiated)

    private static func liftBlockingTheThread(_ image: CGImage) throws -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            log.info("Vision found no subject to lift")
            return nil
        }
        let mask = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
        guard let alpha = alpha(of: mask) else {
            log.error("Vision's subject mask was not one float channel")
            return nil
        }
        return masked(image, alpha: alpha.values, width: alpha.width, height: alpha.height)
    }
}
