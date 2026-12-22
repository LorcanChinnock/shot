import AVFoundation
import Foundation
import Synchronization
import UniformTypeIdentifiers

extension TrimRange {
    public var timeRange: CMTimeRange {
        CMTimeRange(start: CMTime(seconds: start, preferredTimescale: VideoTimescale.standard), end: CMTime(seconds: end, preferredTimescale: VideoTimescale.standard))
    }
}

public enum AVVideoAssembler {
    public static func trim(
        _ input: URL, kept: [TrimRange], speed: Double, muted: Bool, to output: URL, as fileType: AVFileType?,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> Bool {
        let asset = AVURLAsset(url: input)
        let fileType = try fileType ?? Self.fileType(of: input)
        let audio = muted ? [] : try await asset.loadTracks(withMediaType: .audio)
        if speed != 1, !audio.isEmpty {
            return try await retime(asset, audio: audio, kept: kept, speed: speed, to: output, as: fileType, progress: progress)
        }
        let edited = kept.count > 1 || audio.isEmpty && (muted || speed != 1) ? try await composition(of: asset, kept: kept, audio: audio, speed: speed) : nil
        let source: AVAsset = edited ?? asset

        let passthrough = await AVAssetExportSession.compatibility(ofExportPreset: AVAssetExportPresetPassthrough, with: source, outputFileType: fileType)
        let preset = passthrough ? AVAssetExportPresetPassthrough : AVAssetExportPresetHighestQuality
        guard let export = AVAssetExportSession(asset: source, presetName: preset) else {
            throw VideoTrimmer.TrimError.exportFailed
        }
        guard export.supportedFileTypes.contains(fileType) else {
            throw VideoTrimmer.TrimError.unsupportedFileType
        }
        if edited == nil {
            export.timeRange = kept[0].timeRange
        }
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        try await export.export(to: output, as: fileType, progress: progress)
        return passthrough
    }

    private static func fileType(of url: URL) throws -> AVFileType {
        guard let identifier = UTType(filenameExtension: url.pathExtension)?.identifier else {
            throw VideoTrimmer.TrimError.unsupportedFileType
        }
        return AVFileType(rawValue: identifier)
    }

    private static func composition(of asset: AVURLAsset, kept: [TrimRange], audio: [AVAssetTrack], speed: Double) async throws -> AVMutableComposition {
        let composition = AVMutableComposition()
        for track in try await asset.loadTracks(withMediaType: .video) {
            try insert(kept, of: track, into: composition, speed: speed)
                .preferredTransform = try await track.load(.preferredTransform)
        }
        for track in audio {
            try insert(kept, of: track, into: composition, speed: speed)
        }
        return composition
    }

    private static func retime(
        _ asset: AVURLAsset, audio: [AVAssetTrack], kept: [TrimRange], speed: Double, to output: URL, as fileType: AVFileType,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> Bool {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("Shot/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let videoURL = scratch.appendingPathComponent("video.mp4")
        let passthrough = try await trim(
            asset.url, kept: kept, speed: speed, muted: true, to: videoURL, as: .mp4, progress: ExportProgress.stage(progress, from: 0, to: 0.7)
        )

        let retimed = AVMutableComposition()
        for track in audio {
            try insert(kept, of: track, into: retimed, speed: speed)
        }
        guard let export = AVAssetExportSession(asset: retimed, presetName: AVAssetExportPresetAppleM4A) else {
            throw VideoTrimmer.TrimError.exportFailed
        }
        export.audioTimePitchAlgorithm = .spectral
        let audioURL = scratch.appendingPathComponent("audio.m4a")
        try await export.export(to: audioURL, as: .m4a, progress: ExportProgress.stage(progress, from: 0.7, to: 0.85))

        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        try await mux(video: videoURL, audio: audioURL, to: output, as: fileType, progress: ExportProgress.stage(progress, from: 0.85, to: 1))
        return passthrough
    }

    static func mux(
        video: URL, audio: URL, to output: URL, as fileType: AVFileType, progress: @escaping @Sendable (Double) -> Void = { _ in },
        isCancelled: @escaping @Sendable () -> Bool = { false }
    ) async throws {
        let writer = try AVAssetWriter(outputURL: output, fileType: fileType)
        let videoAsset = AVURLAsset(url: video)
        let duration = try await videoAsset.load(.duration)
        var copies: [SampleCopy] = []
        for (asset, type) in [(videoAsset, AVMediaType.video), (AVURLAsset(url: audio), .audio)] {
            guard let track = try await asset.loadTracks(withMediaType: type).first else {
                throw VideoTrimmer.TrimError.exportFailed
            }
            let reader = try AVAssetReader(asset: asset)
            reader.timeRange = CMTimeRange(start: .zero, duration: duration)
            let trackOutput = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
            reader.add(trackOutput)
            let (formats, transform) = try await track.load(.formatDescriptions, .preferredTransform)
            let input = AVAssetWriterInput(mediaType: type, outputSettings: nil, sourceFormatHint: formats.first)
            input.transform = transform
            writer.add(input)
            copies.append(try SampleCopy(trackOutput, from: reader, to: input))
        }
        try await run(copies, into: writer, duration: duration, progress: progress, isCancelled: isCancelled)
    }

    struct SampleCopy {
        let input: AVAssetWriterInput
        let next: () throws -> CMSampleBuffer?

        init(to input: AVAssetWriterInput, next: @escaping () throws -> CMSampleBuffer?) {
            self.input = input
            self.next = next
        }

        init(_ output: AVAssetReaderOutput, from reader: AVAssetReader, to input: AVAssetWriterInput) throws {
            guard reader.startReading() else {
                throw reader.error ?? VideoTrimmer.TrimError.exportFailed
            }
            self.init(to: input) {
                if let sample = output.copyNextSampleBuffer() {
                    return sample
                }
                if reader.status == .failed {
                    throw reader.error ?? VideoTrimmer.TrimError.exportFailed
                }
                return nil
            }
        }
    }

    static func run(
        _ copies: [SampleCopy], into writer: AVAssetWriter, duration: CMTime, progress: @escaping @Sendable (Double) -> Void,
        isCancelled: @escaping @Sendable () -> Bool = { false }
    ) async throws {
        guard writer.startWriting() else {
            throw writer.error ?? VideoTrimmer.TrimError.exportFailed
        }
        writer.startSession(atSourceTime: .zero)
        do {
            nonisolated(unsafe) let (pending, sharedWriter) = (copies, writer)
            let cancelled = Mutex(false)
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    DispatchQueue(label: "Shot.mux").async {
                        continuation.resume(with: Result {
                            try Self.copySamples(pending, into: sharedWriter, duration: duration.seconds, progress: progress) {
                                cancelled.withLock { $0 } || isCancelled()
                            }
                        })
                    }
                }
            } onCancel: {
                cancelled.withLock { $0 = true }
            }
            try Task.checkCancellation()
        } catch {
            writer.cancelWriting()
            throw error
        }
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? VideoTrimmer.TrimError.exportFailed
        }
        progress(1)
    }

    private static func copySamples(
        _ copies: [SampleCopy], into writer: AVAssetWriter,
        duration: Double, progress: (Double) -> Void, isCancelled: () -> Bool
    ) throws {
        var copies = copies
        var reported = 0.0
        while !copies.isEmpty {
            if isCancelled() {
                throw CancellationError()
            }
            var appended = false
            for index in copies.indices.reversed() where copies[index].input.isReadyForMoreMediaData {
                if let buffer = try copies[index].next() {
                    guard copies[index].input.append(buffer) else {
                        throw writer.error ?? VideoTrimmer.TrimError.exportFailed
                    }
                    appended = true
                    if copies[index].input.mediaType == .video, duration > 0 {
                        let fraction = min(1, CMSampleBufferGetPresentationTimeStamp(buffer).seconds / duration)
                        if fraction > reported {
                            reported = fraction
                            progress(fraction)
                        }
                    }
                } else {
                    copies[index].input.markAsFinished()
                    copies.remove(at: index)
                }
            }
            if !appended {
                guard writer.status == .writing else {
                    throw writer.error ?? VideoTrimmer.TrimError.exportFailed
                }
                Thread.sleep(forTimeInterval: 0.002)
            }
        }
    }

    @discardableResult
    private static func insert(_ kept: [TrimRange], of track: AVAssetTrack, into composition: AVMutableComposition, speed: Double) throws -> AVMutableCompositionTrack {
        guard let copy = composition.addMutableTrack(withMediaType: track.mediaType, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw VideoTrimmer.TrimError.exportFailed
        }
        var cursor = CMTime.zero
        for section in kept {
            let source = section.timeRange
            try copy.insertTimeRange(source, of: track, at: cursor)
            cursor = cursor + source.duration
        }
        if speed != 1 {
            copy.scaleTimeRange(CMTimeRange(start: .zero, duration: cursor), toDuration: CMTimeMultiplyByFloat64(cursor, multiplier: 1 / speed))
        }
        return copy
    }

    public static func concatenate(_ segments: [URL], audio: [VideoConcatenator.SegmentAudio], to output: URL, muting muted: CutList) async throws {
        let composition = AVMutableComposition()
        var cursor = CMTime.zero
        for url in segments {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            let range = CMTimeRange(start: .zero, duration: duration)
            if audio.isEmpty {
                try await composition.insertTimeRange(range, of: asset, at: cursor)
            } else if let video = try await asset.loadTracks(withMediaType: .video).first,
                      let target = composition.tracks(withMediaType: .video).first ?? composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try target.insertTimeRange(range, of: video, at: cursor)
            }
            cursor = cursor + duration
        }
        if audio.isEmpty {
            silence(composition.tracks(withMediaType: .audio), over: muted, before: cursor)
        }
        let mixURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: mixURL) }
        let mixed = AVURLAsset(url: mixURL)
        if !audio.isEmpty, try await mix(audio, of: segments, mutingMicrophone: muted, to: mixURL),
           let track = try await mixed.loadTracks(withMediaType: .audio).first,
           let target = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            let length = min(try await track.load(.timeRange).end, cursor)
            try withExtendedLifetime(mixed) { try target.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: track, at: .zero) }
        }
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw VideoConcatenator.ConcatError.exportFailed
        }
        try await export.export(to: output, as: .mp4)
    }

    private static func silence(_ tracks: [AVMutableCompositionTrack], over muted: CutList, before end: CMTime) {
        for track in tracks {
            for cut in muted.cuts {
                let range = CMTimeRange(start: CMTime(seconds: cut.lowerBound, preferredTimescale: VideoTimescale.standard), end: min(CMTime(seconds: cut.upperBound, preferredTimescale: VideoTimescale.standard), end))
                guard range.duration > .zero else {
                    continue
                }
                track.removeTimeRange(range)
                track.insertEmptyTimeRange(range)
            }
        }
    }

    private static func mix(_ audio: [VideoConcatenator.SegmentAudio], of segments: [URL], mutingMicrophone muted: CutList, to output: URL) async throws -> Bool {
        let composition = AVMutableComposition()
        guard let system = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
              let microphone = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw VideoConcatenator.ConcatError.exportFailed
        }
        var cursor = CMTime.zero
        for (segment, files) in zip(segments, audio) {
            let duration = try await AVURLAsset(url: segment).load(.duration)
            for (url, target) in [(files.system, system), (files.microphone, microphone)] {
                let source = AVURLAsset(url: url)
                guard let track = try? await source.loadTracks(withMediaType: .audio).first, let length = try? await track.load(.timeRange).end else {
                    continue
                }
                try withExtendedLifetime(source) { try target.insertTimeRange(CMTimeRange(start: .zero, duration: min(length, duration)), of: track, at: cursor) }
            }
            cursor = cursor + duration
        }
        silence([microphone], over: muted, before: cursor)
        for track in composition.tracks where track.segments.allSatisfy(\.isEmpty) {
            composition.removeTrack(track)
        }
        guard !composition.tracks.isEmpty else {
            return false
        }
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
            throw VideoConcatenator.ConcatError.exportFailed
        }
        try await export.export(to: output, as: .m4a)
        return true
    }
}
