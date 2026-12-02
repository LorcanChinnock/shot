import AVFoundation
import Foundation

public enum AVVideoWriter {
    public static func write(
        _ project: Project, to output: URL, as fileType: AVFileType, progress: @escaping @Sendable (Double) -> Void = { _ in },
        codec: (_ frameRate: Int) -> VideoCodec
    ) async throws {
        let built = try await CompositionBuilder.build(project)
        let frameRate = Int((1 / built.videoComposition.frameDuration.seconds).rounded())
        let preset = codec(frameRate) == .hevc ? AVAssetExportPresetHEVCHighestQuality : AVAssetExportPresetHighestQuality
        guard let export = AVAssetExportSession(asset: built.asset, presetName: preset) else {
            throw ProjectExporter.ExportError.failed
        }
        guard export.supportedFileTypes.contains(fileType) else {
            throw ProjectExporter.ExportError.unsupportedFileType
        }
        export.videoComposition = built.videoComposition
        export.audioMix = built.audioMix
        export.audioTimePitchAlgorithm = .spectral
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        try await export.export(to: output, as: fileType, progress: progress)
    }
}
