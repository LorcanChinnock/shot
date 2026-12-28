import CoreGraphics
import Foundation
import os

private let log = Logger.shot("gif")

public struct GIFFramePlan: Equatable, Sendable {
    public let size: CGSize
    public let frameCount: Int
    public let frameDelay: Double
    public let truncated: Bool
    private let range: TrimRange
    private let cuts: CutList
    private let step: Double

    public init(sourceSize: CGSize, range: TrimRange, cuts: CutList = CutList(), fps: Double, maxWidth: CGFloat?, speed: Double = 1) {
        let sourceWidth = abs(sourceSize.width), sourceHeight = abs(sourceSize.height)
        let width = min(maxWidth ?? sourceWidth, sourceWidth)
        size = CGSize(width: width, height: sourceWidth == 0 ? 0 : (sourceHeight * width / sourceWidth).rounded())
        let length = cuts.keptLength(in: range) / speed
        frameCount = max(1, Int((min(length, GIFExporter.maxDuration) * fps).rounded(.down)))
        frameDelay = 1 / fps
        truncated = length > GIFExporter.maxDuration
        self.range = range
        self.cuts = cuts
        step = speed / fps
    }

    public func delay(ofFrame index: Int) -> Double {
        let end = (Double(index + 1) * 100 * frameDelay).rounded()
        let start = (Double(index) * 100 * frameDelay).rounded()
        return (end - start) / 100
    }

    public func sourceTime(ofFrame index: Int) -> Double {
        cuts.sourceTime(at: Double(index) * step, in: range)
    }

    public func sampleFrames(_ count: Int) -> [Int] {
        let count = max(1, min(count, frameCount))
        return (0..<count).map { Int((Double($0) + 0.5) * Double(frameCount) / Double(count)) }
    }

    var estimateFrames: [Int] {
        let samples = max(GIFExporter.fewestEstimateSamples, Int((Double(frameCount) * frameDelay / GIFExporter.estimateSpacing).rounded(.up)))
        let pairs = sampleFrames(samples).flatMap { [$0, $0 + 1] }.filter { $0 < frameCount }
        return Set([0] + pairs).sorted()
    }
}

public enum GIFExporter {
    public static let maxDuration: Double = 60
    static let estimateSpacing = 0.5
    static let fewestEstimateSamples = 6

    public struct Result: Sendable {
        public let frameCount: Int
        public let truncated: Bool
        public var skippedFrames = 0
    }

    public enum ExportError: LocalizedError, Equatable {
        case noVideoTrack
        case cannotCreateDestination
        case finalizeFailed
        case noFramesDecoded(reason: String)

        static func decodeFailure(_ error: any Error) -> ExportError {
            .noFramesDecoded(reason: ExportProgress.message(for: error))
        }

        public var errorDescription: String? {
            switch self {
            case .noVideoTrack: String(localized: "The recording has no video track")
            case .cannotCreateDestination: String(localized: "Couldn't create the GIF file")
            case .finalizeFailed: String(localized: "Couldn't finish writing the GIF")
            case let .noFramesDecoded(reason): String(localized: "Couldn't read the video's frames: \(reason)")
            }
        }
    }

    @discardableResult
    public static func export(
        videoURL: URL,
        to outputURL: URL,
        range: TrimRange? = nil,
        cuts: CutList = CutList(),
        fps: Double = 12,
        maxWidth: CGFloat? = 720,
        speed: Double = 1,
        progress: @Sendable (Double) -> Void = { _ in }
    ) async throws -> Result {
        try await export(
            VideoFrames(url: videoURL), to: outputURL, range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed,
            progress: progress
        )
    }

    @discardableResult
    public static func export(
        _ frames: VideoFrames,
        to outputURL: URL,
        range: TrimRange? = nil,
        cuts: CutList = CutList(),
        fps: Double = 12,
        maxWidth: CGFloat? = 720,
        speed: Double = 1,
        progress: @Sendable (Double) -> Void = { _ in }
    ) async throws -> Result {
        let plan = try plan(of: frames, range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed)
        guard FileManager.default.createFile(atPath: outputURL.path, contents: nil), let file = try? FileHandle(forWritingTo: outputURL) else {
            throw ExportError.cannotCreateDestination
        }
        var finished = false
        defer {
            try? file.close()
            if !finished {
                try? FileManager.default.removeItem(at: outputURL)
            }
        }
        let writer = GIFStreamWriter() { try file.write(contentsOf: $0) }
        let times = (0..<plan.frameCount).map(plan.sourceTime(ofFrame:))
        var index = 0
        var fill = GIFFrameFill<CGImage>()
        try await frames.readFrames(at: times, maxSize: plan.size, tolerance: tolerance(fps)) { frame in
            try Task.checkCancellation()
            if case let .failure(error) = frame.decoded {
                log.error("Frame at \(frame.requestedTime, privacy: .public) s didn't decode: \(ExportProgress.diagnosis(of: error), privacy: .public)")
            }
            if let next = fill.next(frame.decoded.map { $0.image }, delay: plan.delay(ofFrame: index)) {
                try writer.add(next.image, delay: next.delay)
            }
            index += 1
            progress(Double(index) / Double(plan.frameCount))
        }
        guard fill.written > 0 else {
            throw ExportError.decodeFailure(fill.lastError ?? CocoaError(.fileReadCorruptFile))
        }
        if fill.skipped > 0 {
            log.notice("\(fill.skipped, privacy: .public) of \(plan.frameCount, privacy: .public) frames didn't decode and repeat the frame before them")
        }
        try writer.finish()
        finished = true
        return Result(frameCount: fill.written, truncated: plan.truncated, skippedFrames: fill.skipped)
    }

    public static func estimatedSize(
        of videoURL: URL, range: TrimRange? = nil, cuts: CutList = CutList(), fps: Double, maxWidth: CGFloat?, speed: Double = 1
    ) async throws -> Int {
        try await estimatedSize(of: VideoFrames(url: videoURL), range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed)
    }

    public static func estimatedSize(
        of frames: VideoFrames, range: TrimRange? = nil, cuts: CutList = CutList(), fps: Double, maxWidth: CGFloat?, speed: Double = 1
    ) async throws -> Int {
        let plan = try plan(of: frames, range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed)
        let indices = plan.estimateFrames
        let writer = GIFStreamWriter() { _ in }
        var whole: Int?, change = 0, changes = 0, read = 0, previous: Int?
        var lastError: (any Error)?
        try await frames.readFrames(at: indices.map(plan.sourceTime(ofFrame:)), maxSize: plan.size, tolerance: tolerance(fps)) { frame in
            try Task.checkCancellation()
            let index = indices[read]
            read += 1
            switch frame.decoded {
            case let .failure(error):
                lastError = error
            case let .success(decoded):
                let before = writer.bytesWritten
                try writer.add(decoded.image, delay: plan.delay(ofFrame: index))
                let bytes = writer.bytesWritten - before
                if whole == nil {
                    whole = bytes
                } else if previous == index - 1 {
                    change += bytes
                    changes += 1
                }
                previous = index
            }
        }
        guard let whole else {
            throw ExportError.decodeFailure(lastError ?? CocoaError(.fileReadCorruptFile))
        }
        return extrapolate(wholeFrameBytes: whole, changeBytes: changes == 0 ? 0 : Double(change) / Double(changes), totalFrames: plan.frameCount)
    }

    static func extrapolate(wholeFrameBytes: Int, changeBytes: Double, totalFrames: Int) -> Int {
        wholeFrameBytes + Int((changeBytes * Double(max(0, totalFrames - 1))).rounded())
    }

    private static func plan(of frames: VideoFrames, range: TrimRange?, cuts: CutList, fps: Double, maxWidth: CGFloat?, speed: Double) throws -> GIFFramePlan {
        guard let size = frames.size else {
            throw ExportError.noVideoTrack
        }
        return GIFFramePlan(sourceSize: size, range: range ?? TrimRange(duration: frames.duration), cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed)
    }

    private static func tolerance(_ fps: Double) -> Double {
        0.5 / fps
    }

    @discardableResult
    public static func export(
        composition: ProjectComposition,
        to outputURL: URL,
        fps: Double = 12,
        maxWidth: CGFloat? = 720,
        speed: Double = 1,
        progress: @Sendable (Double) -> Void = { _ in }
    ) async throws -> Result {
        try await export(VideoFrames(composition), to: outputURL, fps: fps, maxWidth: maxWidth, speed: speed, progress: progress)
    }

    public static func estimatedSize(of composition: ProjectComposition, fps: Double, maxWidth: CGFloat?, speed: Double = 1) async throws -> Int {
        try await estimatedSize(of: VideoFrames(composition), fps: fps, maxWidth: maxWidth, speed: speed)
    }
}
