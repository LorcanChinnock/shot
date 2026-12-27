import CoreGraphics
import Foundation
import Vision
import os

private let log = Logger.shot("text")

private enum VisionQueueOffTheCooperativePool {
    static let readsAtOnce = 2
    static let queue = DispatchQueue(label: "com.lorcanwashere.Shot.text-recognition", qos: .userInitiated, attributes: .concurrent)
    static let freeReadSlots = DispatchSemaphore(value: readsAtOnce)

    static func run<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                freeReadSlots.wait()
                defer { freeReadSlots.signal() }
                continuation.resume(with: Result { try work() })
            }
        }
    }
}

public enum TextRecognizer {
    public static func recognize(_ image: CGImage) async throws -> CaptureText {
        do {
            return try await recognize(image, level: .accurate)
        } catch is CancellationError {
            throw CancellationError()
        } catch let accurateError {
            log.error("Accurate text recognition failed, so reading with the fast one: \(accurateError, privacy: .public)")
            do {
                return try await recognize(image, level: .fast)
            } catch {
                throw accurateError
            }
        }
    }

    static func recognize(_ image: CGImage, level: VNRequestTextRecognitionLevel) async throws -> CaptureText {
        try Task.checkCancellation()
        let text = try await VisionQueueOffTheCooperativePool.run {
            try readBlockingTheThread(image, level: level)
        }
        try Task.checkCancellation()
        return text
    }

    private static func readBlockingTheThread(_ image: CGImage, level: VNRequestTextRecognitionLevel) throws -> CaptureText {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = level
        try VNImageRequestHandler(cgImage: image).perform([request])
        let size = CGSize(width: image.width, height: image.height)
        let bounds = CGRect(origin: .zero, size: size)
        func pixels(_ normalizedFromBottomLeft: CGRect) -> CGRect {
            let fromTopLeft = CGRect(
                x: normalizedFromBottomLeft.minX * size.width,
                y: (1 - normalizedFromBottomLeft.maxY) * size.height,
                width: normalizedFromBottomLeft.width * size.width,
                height: normalizedFromBottomLeft.height * size.height
            )
            return fromTopLeft.integral.intersection(bounds)
        }
        let lines = (request.results ?? []).compactMap { observation -> CaptureText.Line? in
            guard let candidate = observation.topCandidates(1).first,
                  !candidate.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            let text = candidate.string
            let box = pixels(observation.boundingBox)
            let words = CaptureText.Line.wordRanges(in: text).map { range in
                CaptureText.Word(text: String(text[range]), box: (try? candidate.boundingBox(for: range)).map { pixels($0.boundingBox) } ?? box)
            }
            return CaptureText.Line(text: text, box: box, confidence: Double(candidate.confidence), words: words)
        }
        return CaptureText(width: image.width, height: image.height, lines: CaptureText.readingOrder(lines))
    }

    public static func recognize(fileAt url: URL) async throws -> CaptureText? {
        guard let image = ImageCodec.image(at: url) else {
            return nil
        }
        return try await recognize(image)
    }
}
