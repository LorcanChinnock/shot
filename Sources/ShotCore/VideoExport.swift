import Foundation

public enum VideoExportFormat: String, CaseIterable, Sendable {
    case mp4, gif

    public var fileExtension: String { rawValue }
}

public struct VideoExportOptions: Equatable, Sendable {
    public static let gifFrameRates = [10, 15, 24]
    public static let originalWidth = 0
    public static let gifWidths = [480, 720, 1080, originalWidth]
    public static let speeds: [Double] = [1, 1.5, 2]

    public var format: VideoExportFormat
    public var gifFrameRate: Int
    public var gifWidth: Int
    public var muted: Bool
    public var speed: Double

    public init(format: VideoExportFormat = .mp4, gifFrameRate: Int = 15, gifWidth: Int = 720, muted: Bool = false, speed: Double = 1) {
        self.format = format
        self.gifFrameRate = gifFrameRate
        self.gifWidth = gifWidth
        self.muted = muted
        self.speed = speed
    }

    public static let `default` = VideoExportOptions()

    public var isDefault: Bool { self == Self.default }

    public var gifMaxWidth: CGFloat? { gifWidth == Self.originalWidth ? nil : CGFloat(gifWidth) }

    public func outputLength(of range: TrimRange, cuts: CutList = CutList()) -> Double { cuts.keptLength(in: range) / speed }
}

extension VideoExportOptions {
    public var gifSummary: String {
        let seconds = Int(GIFExporter.maxDuration)
        return gifWidth == Self.originalWidth
            ? String(localized: "\(gifFrameRate) fps, full width, first \(seconds) seconds.")
            : String(localized: "\(gifFrameRate) fps, up to \(gifWidth) px wide, first \(seconds) seconds.")
    }
}
