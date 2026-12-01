import AVFoundation
import Foundation

public enum VideoTrimmer {
    public enum TrimError: LocalizedError {
        case unsupportedFileType
        case exportFailed
        case nothingLeft

        public var errorDescription: String? {
            switch self {
            case .unsupportedFileType: String(localized: "Can't write this kind of video")
            case .exportFailed: String(localized: "Couldn't export the trimmed video")
            case .nothingLeft: String(localized: "The cuts leave nothing to export")
            }
        }
    }

    @discardableResult
    public static func trim(
        _ input: URL, range: TrimRange, cuts: CutList = CutList(), speed: Double = 1, muted: Bool = false, to output: URL, as fileType: AVFileType? = nil,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> Bool {
        let kept = cuts.kept(in: range)
        guard !kept.isEmpty else {
            throw TrimError.nothingLeft
        }
        return try await AVVideoAssembler.trim(input, kept: kept, speed: speed, muted: muted, to: output, as: fileType, progress: progress)
    }

    public static func estimatedSize(of input: URL, range: TrimRange, cuts: CutList = CutList(), speed: Double = 1, muted: Bool = false) async throws -> Int {
        let rates = try await AVVideoReader.bitRates(of: input)
        let kept = cuts.kept(in: range)
        let videoLength = try await AVVideoReader.syncTimes(atOrBefore: kept.map(\.start), in: input).map { copiedLength(of: kept, syncTimes: $0) }
        return estimatedBytes(videoBitRate: rates.video, audioBitRate: rates.audio, videoLength: videoLength, length: cuts.keptLength(in: range), speed: speed, muted: muted)
    }

    static func estimatedBytes(videoBitRate: Double, audioBitRate: Double, videoLength: Double? = nil, length: Double, speed: Double, muted: Bool) -> Int {
        let audio = muted ? 0 : audioBitRate * length / speed
        return Int(((videoBitRate * (videoLength ?? length) + audio) / 8).rounded())
    }

    static func copiedLength(of kept: [TrimRange], syncTimes: [Double]) -> Double {
        zip(kept, syncTimes).reduce(0) { $0 + $1.0.end - min($1.1, $1.0.start) }
    }
}
