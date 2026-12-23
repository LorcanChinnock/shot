import AVFoundation

final class ProjectFrameSource {
    private static let framesDrawnTogether = 4

    private let tracks: [CMPersistentTrackID: TrackFrames]
    private let instructions: [ProjectInstruction]
    private let frameDuration: CMTime
    private let duration: CMTime
    private let drawer = ProjectFrameDrawer()
    private let buffers: CVPixelBufferPool
    private var nextTime = CMTime.zero
    private var drawn: [CMSampleBuffer] = []

    init(_ built: ProjectComposition) throws {
        let size = built.videoComposition.renderSize
        var attributes: [String: Any] = ProjectFrameDrawer.pixelFormat
        attributes[kCVPixelBufferWidthKey as String] = Int(size.width)
        attributes[kCVPixelBufferHeightKey as String] = Int(size.height)
        attributes[kCVPixelBufferIOSurfacePropertiesKey as String] = [String: Any]()
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool)
        guard let pool else {
            throw ProjectExporter.ExportError.failed
        }
        buffers = pool
        tracks = try Dictionary(uniqueKeysWithValues: built.asset.tracks(withMediaType: .video).map { ($0.trackID, try TrackFrames(of: $0, in: built.asset)) })
        instructions = built.videoComposition.instructions.compactMap { $0 as? ProjectInstruction }
        frameDuration = built.videoComposition.frameDuration
        duration = built.asset.duration
    }

    func next() throws -> CMSampleBuffer? {
        if drawn.isEmpty {
            drawn = try drawNextFrames().reversed()
        }
        return drawn.popLast()
    }

    private struct Frame {
        let time: CMTime
        let instruction: ProjectInstruction
        let sources: [CMPersistentTrackID: CVPixelBuffer]
        let output: CVPixelBuffer
    }

    private func drawNextFrames() throws -> [CMSampleBuffer] {
        var frames: [Frame] = []
        while frames.count < Self.framesDrawnTogether, nextTime < duration, let instruction = instructions.last(where: { $0.timeRange.start <= nextTime }) {
            var sources: [CMPersistentTrackID: CVPixelBuffer] = [:]
            for case let .picture(layer) in instruction.layers {
                sources[layer.trackID] = try tracks[layer.trackID]?.frame(at: nextTime, in: layer.clip)
            }
            frames.append(Frame(time: nextTime, instruction: instruction, sources: sources, output: try emptyBuffer()))
            nextTime = nextTime + frameDuration
        }
        nonisolated(unsafe) let batch = frames
        DispatchQueue.concurrentPerform(iterations: batch.count) { index in
            autoreleasepool {
                let frame = batch[index]
                _ = drawer.draw(frame.instruction, at: frame.time.seconds, into: frame.output) { frame.sources[$0.trackID] }
            }
        }
        return try frames.map { frame in
            try CMSampleBuffer(
                imageBuffer: frame.output, formatDescription: CMVideoFormatDescription(imageBuffer: frame.output),
                sampleTiming: CMSampleTimingInfo(duration: frameDuration, presentationTimeStamp: frame.time, decodeTimeStamp: .invalid)
            )
        }
    }

    private func emptyBuffer() throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, buffers, &buffer)
        guard let buffer else {
            throw ProjectExporter.ExportError.failed
        }
        CVBufferRemoveAllAttachments(buffer)
        return buffer
    }
}

private final class TrackFrames {
    private let reader: AVAssetReader
    private let output: AVAssetReaderTrackOutput
    private var shown: (time: CMTime, picture: CVPixelBuffer)?
    private var upcoming: (time: CMTime, picture: CVPixelBuffer)?

    init(of track: AVAssetTrack, in asset: AVAsset) throws {
        reader = try AVAssetReader(asset: asset)
        output = AVAssetReaderTrackOutput(track: track, outputSettings: ProjectFrameDrawer.pixelFormat)
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else {
            throw reader.error ?? ProjectExporter.ExportError.failed
        }
        upcoming = try read()
    }

    func frame(at time: CMTime, in clip: Clip) throws -> CVPixelBuffer? {
        while let next = upcoming, next.time <= time {
            shown = next
            upcoming = try read()
        }
        if let shown, shown.time.seconds >= clip.start - Self.rounding {
            return shown.picture
        }
        return upcoming.flatMap { $0.time.seconds < clip.end ? $0.picture : nil }
    }

    private static let rounding = 1 / Double(VideoTimescale.standard)

    private func read() throws -> (time: CMTime, picture: CVPixelBuffer)? {
        while let sample = output.copyNextSampleBuffer() {
            if let picture = sample.imageBuffer {
                return (sample.presentationTimeStamp, picture)
            }
        }
        if reader.status == .failed {
            throw reader.error ?? ProjectExporter.ExportError.failed
        }
        return nil
    }
}
