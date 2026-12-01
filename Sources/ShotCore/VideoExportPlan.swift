import AVFoundation
import Foundation

public enum VideoExportPlan: Equatable, Sendable {
    case trimmed(source: URL, range: TrimRange, cuts: CutList, speed: Double, muted: Bool, fileType: AVFileType?)
    case trimmedGIF(source: URL, range: TrimRange, cuts: CutList, fps: Double, maxWidth: CGFloat?, speed: Double)
    case composite(Project, fileType: AVFileType)
    case compositeGIF(Project, fps: Double, maxWidth: CGFloat?, speed: Double)

    public init(project: Project, options: VideoExportOptions) {
        let fps = Double(options.gifFrameRate)
        guard let trim = project.trimEdit else {
            var drawn = project
            if options.muted {
                for index in drawn.tracks.indices where drawn.tracks[index].kind == .audio {
                    drawn.tracks[index].isMuted = true
                }
            }
            switch options.format {
            case .mp4: self = .composite(drawn, fileType: .mp4)
            case .gif: self = .compositeGIF(drawn, fps: fps, maxWidth: options.gifMaxWidth, speed: options.speed)
            }
            return
        }
        switch options.format {
        case .mp4:
            self = .trimmed(source: trim.source, range: trim.range, cuts: trim.cuts, speed: options.speed, muted: options.muted, fileType: .mp4)
        case .gif:
            self = .trimmedGIF(source: trim.source, range: trim.range, cuts: trim.cuts, fps: fps, maxWidth: options.gifMaxWidth, speed: options.speed)
        }
    }

    public static func copy(of project: Project, as fileType: AVFileType) -> VideoExportPlan {
        guard let trim = project.trimEdit else {
            return .composite(project, fileType: fileType)
        }
        return .trimmed(source: trim.source, range: trim.range, cuts: trim.cuts, speed: 1, muted: false, fileType: nil)
    }

    public struct Outcome: Equatable, Sendable {
        public var frameCount: Int?
        public var truncated: Bool
        public var passthrough: Bool
    }

    @discardableResult
    public func run(
        to output: URL,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> Outcome {
        switch self {
        case let .trimmed(source, range, cuts, speed, muted, fileType):
            let passthrough = try await VideoTrimmer.trim(source, range: range, cuts: cuts, speed: speed, muted: muted, to: output, as: fileType, progress: progress)
            return Outcome(frameCount: nil, truncated: false, passthrough: passthrough)
        case let .trimmedGIF(source, range, cuts, fps, maxWidth, speed):
            let result = try await GIFExporter.export(videoURL: source, to: output, range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed, progress: progress)
            return Outcome(frameCount: result.frameCount, truncated: result.truncated, passthrough: false)
        case let .composite(project, fileType):
            try await ProjectExporter.export(project, to: output, as: fileType, progress: progress)
            return Outcome(frameCount: nil, truncated: false, passthrough: false)
        case let .compositeGIF(project, fps, maxWidth, speed):
            let frames = try await VideoFrames(CompositionBuilder.build(project))
            let result = try await GIFExporter.export(frames, to: output, fps: fps, maxWidth: maxWidth, speed: speed, progress: progress)
            return Outcome(frameCount: result.frameCount, truncated: result.truncated, passthrough: false)
        }
    }

    public func estimate() async throws -> Int {
        switch self {
        case let .trimmed(source, range, cuts, speed, muted, _):
            try await VideoTrimmer.estimatedSize(of: source, range: range, cuts: cuts, speed: speed, muted: muted)
        case let .trimmedGIF(source, range, cuts, fps, maxWidth, speed):
            try await GIFExporter.estimatedSize(of: source, range: range, cuts: cuts, fps: fps, maxWidth: maxWidth, speed: speed)
        case let .composite(project, _):
            ProjectExporter.estimatedSize(of: project)
        case let .compositeGIF(project, fps, maxWidth, speed):
            try await GIFExporter.estimatedSize(of: VideoFrames(CompositionBuilder.build(project)), fps: fps, maxWidth: maxWidth, speed: speed)
        }
    }
}

extension VideoExportPlan {
    public enum Kind: String, Sendable {
        case trimmed, trimmedGIF, composite, compositeGIF
    }

    public var kind: Kind {
        switch self {
        case .trimmed: .trimmed
        case .trimmedGIF: .trimmedGIF
        case .composite: .composite
        case .compositeGIF: .compositeGIF
        }
    }
}
