import AVFoundation
import Foundation

public enum ProjectExporter {
    public enum ExportError: LocalizedError {
        case failed
        case unsupportedFileType

        public var errorDescription: String? {
            switch self {
            case .failed: String(localized: "Couldn't export the video")
            case .unsupportedFileType: String(localized: "Can't write this kind of video")
            }
        }
    }

    static let largestH264Canvas = CGSize(width: 2560, height: 1600)

    static func usesHEVC(canvas: CGSize, frameRate: Int) -> Bool {
        RecordingFrameRate.usesHEVC(fps: frameRate)
            || frameRate > 30 && canvas.width * canvas.height > largestH264Canvas.width * largestH264Canvas.height
    }

    public static func export(
        _ project: Project, to output: URL, as fileType: AVFileType = .mp4, progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws {
        try await AVVideoWriter.write(project, to: output, as: fileType, progress: progress) { frameRate in
            usesHEVC(canvas: project.outputRect.size, frameRate: frameRate) ? .hevc : .h264
        }
    }

    public static func estimatedSize(of project: Project) -> Int {
        let pixels = Double(project.outputRect.width * project.outputRect.height)
        let hasSound = project.tracks.contains { $0.kind == .audio && !$0.isMuted && !$0.clips.isEmpty }
        let bitRate = pixels * 30 * 0.07 + (hasSound ? 128_000 : 0)
        return Int((bitRate * project.duration / 8).rounded())
    }
}
