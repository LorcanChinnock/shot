import CoreGraphics
import Foundation
import Vision
import os

private let log = Logger.shot("text")

private let visionBlocksItsThreadSoReadsTakeTurns = OneAtATimeQueue()

private actor OneAtATimeQueue {
    private var busy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func run<T: Sendable>(_ work: @Sendable () async throws -> T) async rethrows -> T {
        while busy {
            await withCheckedContinuation { waiting.append($0) }
        }
        busy = true
        defer {
            busy = false
            if !waiting.isEmpty {
                waiting.removeFirst().resume()
            }
        }
        return try await work()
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

    static func recognize(_ image: CGImage, level: RecognizeTextRequest.RecognitionLevel) async throws -> CaptureText {
        let observations = try await visionBlocksItsThreadSoReadsTakeTurns.run {
            var request = RecognizeTextRequest()
            request.recognitionLevel = level
            return try await request.perform(on: image)
        }
        let size = CGSize(width: image.width, height: image.height)
        let bounds = CGRect(origin: .zero, size: size)
        func pixels(_ rect: NormalizedRect) -> CGRect {
            rect.toImageCoordinates(size, origin: .upperLeft).integral.intersection(bounds)
        }
        let lines = observations.compactMap { observation -> CaptureText.Line? in
            guard let candidate = observation.topCandidates(1).first,
                  !candidate.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            let text = candidate.string
            let box = pixels(observation.boundingBox)
            let words = CaptureText.Line.wordRanges(in: text).map { range in
                CaptureText.Word(text: String(text[range]), box: candidate.boundingBox(for: range).map { pixels($0.boundingBox) } ?? box)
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
