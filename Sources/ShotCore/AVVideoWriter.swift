import AVFoundation
import Foundation

public enum AVVideoWriter {
    private static let fileTypes: Set<AVFileType> = [.mp4, .mov, .m4v]
    private static let longestH264Side: CGFloat = 3840
    private static let audioSampleRates: [Double] = [8_000, 11_025, 12_000, 16_000, 22_050, 24_000, 32_000, 44_100, 48_000]
    private static let mostAudioChannels: UInt32 = 2

    public static func write(
        _ project: Project, to output: URL, as fileType: AVFileType, progress: @escaping @Sendable (Double) -> Void = { _ in },
        codec: (_ frameRate: Int) -> VideoCodec
    ) async throws {
        let built = try await CompositionBuilder.build(project)
        let frameRate = Int((1 / built.videoComposition.frameDuration.seconds).rounded())
        guard fileTypes.contains(fileType) else {
            throw ProjectExporter.ExportError.unsupportedFileType
        }
        let frames = try ProjectFrameSource(built)
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }

        let writer = try AVAssetWriter(outputURL: output, fileType: fileType)
        let videoSettings = videoSettings(canvas: built.videoComposition.renderSize, codec: codec(frameRate), frameRate: frameRate)
        let pictures = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        writer.add(pictures)
        var copies = [AVVideoAssembler.SampleCopy(to: pictures, next: frames.next)]

        let sounds = built.asset.tracks(withMediaType: .audio).filter { !$0.segments.allSatisfy(\.isEmpty) }
        if !sounds.isEmpty {
            let mix = AVAssetReaderAudioMixOutput(audioTracks: sounds, audioSettings: nil)
            mix.audioMix = built.audioMix
            mix.audioTimePitchAlgorithm = .spectral
            let reader = try AVAssetReader(asset: built.asset)
            reader.add(mix)
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: try await audioSettings(for: sounds))
            writer.add(input)
            copies.append(try AVVideoAssembler.SampleCopy(mix, from: reader, to: input))
        }
        try await AVVideoAssembler.run(copies, into: writer, duration: built.asset.duration, progress: progress)
    }

    static func encodedSize(canvas: CGSize, codec: VideoCodec) -> CGSize {
        let longest = max(canvas.width, canvas.height)
        guard codec == .h264, longest > longestH264Side else {
            return canvas
        }
        let scale = longestH264Side / longest
        return CompositionBuilder.evenSize(CGSize(width: canvas.width * scale, height: canvas.height * scale))
    }

    private static func videoSettings(canvas: CGSize, codec: VideoCodec, frameRate: Int) -> [String: Any] {
        let size = encodedSize(canvas: canvas, codec: codec)
        return [
            AVVideoCodecKey: codec == .hevc ? AVVideoCodecType.hevc : .h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [AVVideoExpectedSourceFrameRateKey: frameRate],
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ]
    }

    private static func audioSettings(for tracks: [AVMutableCompositionTrack]) async throws -> [String: Any] {
        var formats: [AudioStreamBasicDescription] = []
        for track in tracks {
            formats += try await track.load(.formatDescriptions).compactMap(\.audioStreamBasicDescription)
        }
        let recordedRate = formats.map(\.mSampleRate).max() ?? 0
        return [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: audioSampleRates.first { $0 >= recordedRate } ?? audioSampleRates[audioSampleRates.count - 1],
            AVNumberOfChannelsKey: min(formats.map(\.mChannelsPerFrame).max() ?? mostAudioChannels, mostAudioChannels),
            AVEncoderBitRateStrategyKey: AVAudioBitRateStrategy_Variable,
            AVEncoderAudioQualityForVBRKey: AVAudioQuality.max.rawValue,
        ]
    }
}
