import AVFoundation
import CoreGraphics
import Foundation

public enum AVVideoReader {

    public static func info(of url: URL) async throws -> ImportedMedia {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let video = try await asset.loadTracks(withMediaType: .video)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        var size: CGSize?
        if let track = video.first {
            let (natural, transform) = try await track.load(.naturalSize, .preferredTransform)
            let shown = natural.applying(transform)
            size = CGSize(width: abs(shown.width), height: abs(shown.height))
        }
        return ImportedMedia(source: url, duration: duration, size: size, hasAudio: !audio.isEmpty)
    }

    public static func bitRates(of url: URL) async throws -> (video: Double, audio: Double) {
        let asset = AVURLAsset(url: url)
        var rates: [AVMediaType: Double] = [:]
        for type in [AVMediaType.video, .audio] {
            for track in try await asset.loadTracks(withMediaType: type) {
                rates[type, default: 0] += Double(try await track.load(.estimatedDataRate))
            }
        }
        return (rates[.video] ?? 0, rates[.audio] ?? 0)
    }

    public static func syncTimes(atOrBefore times: [Double], in url: URL) async throws -> [Double]? {
        guard let video = try await AVURLAsset(url: url).loadTracks(withMediaType: .video).first, try await video.load(.canProvideSampleCursors) else {
            return nil
        }
        return times.map { syncTime(atOrBefore: $0, in: video) }
    }

    private static func syncTime(atOrBefore time: Double, in track: AVAssetTrack) -> Double {
        guard let cursor = track.makeSampleCursor(presentationTimeStamp: CMTime(seconds: time, preferredTimescale: VideoTimescale.standard)) else {
            return time
        }
        while !cursor.currentSampleSyncInfo.sampleIsFullSync.boolValue, cursor.stepInPresentationOrder(byCount: -1) == -1 {}
        return cursor.presentationTimeStamp.seconds
    }

    public static func readFrames(of url: URL, at times: [Double], maxSize: CGSize, tolerance: Double?, _ body: (VideoFrame) throws -> Void) async throws {
        try await Self.readFrames(of: AVURLAsset(url: url), at: times, maxSize: maxSize, tolerance: tolerance, body)
    }

    static func readFrames(
        of asset: AVAsset, drawnBy videoComposition: AVVideoComposition? = nil, at times: [Double], maxSize: CGSize, tolerance: Double?,
        _ body: (VideoFrame) throws -> Void
    ) async throws {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.videoComposition = videoComposition
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maxSize
        if let tolerance {
            let tolerance = CMTime(seconds: tolerance, preferredTimescale: VideoTimescale.standard)
            generator.requestedTimeToleranceBefore = tolerance
            generator.requestedTimeToleranceAfter = tolerance
        }
        let requested = times.map { CMTime(seconds: $0, preferredTimescale: VideoTimescale.standard) }
        var waiting: [CMTime: [Int]] = [:]
        for (index, time) in requested.enumerated() {
            waiting[time, default: []].append(index)
        }
        var early: [Int: VideoFrame] = [:]
        var next = 0
        for await result in generator.images(for: requested) {
            guard let index = waiting[result.requestedTime]?.first else {
                continue
            }
            waiting[result.requestedTime]?.removeFirst()
            var decoded = Result { () throws -> (time: Double, image: CGImage) in
                let image = try result.image
                return ((try? result.actualTime.seconds) ?? times[index], image)
            }
            if case .failure = decoded, !Task.isCancelled {
                if let substitute = try? await nearestDecodableFrame(asset, drawnBy: videoComposition, at: requested[index], maxSize: maxSize) {
                    decoded = .success(substitute)
                }
            }
            early[index] = VideoFrame(requestedTime: times[index], decoded: decoded)
            while let frame = early.removeValue(forKey: next) {
                try body(frame)
                next += 1
            }
        }
        try Task.checkCancellation()
        for (_, frame) in early.sorted(by: { $0.key < $1.key }) {
            try body(frame)
        }
    }

    private static let busyDecoderPause: Duration = .milliseconds(20)
    private static var anyNearbyFrame: CMTime { .positiveInfinity }

    private static func nearestDecodableFrame(
        _ asset: AVAsset, drawnBy videoComposition: AVVideoComposition?, at time: CMTime, maxSize: CGSize
    ) async throws -> (time: Double, image: CGImage) {
        try await Task.sleep(for: busyDecoderPause)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.videoComposition = videoComposition
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maxSize
        generator.requestedTimeToleranceBefore = anyNearbyFrame
        generator.requestedTimeToleranceAfter = anyNearbyFrame
        let (image, actual) = try await generator.image(at: time)
        return (actual.seconds, image)
    }

    public static func readMonoSamples(of url: URL, sampleRate: Double, _ body: ([Float]) throws -> Void) async throws {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            return
        }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
            AVNumberOfChannelsKey: 1,
            AVSampleRateKey: sampleRate,
        ])
        reader.add(output)
        guard reader.startReading() else {
            throw reader.error ?? CocoaError(.fileReadUnknown)
        }
        while let buffer = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(buffer) else {
                continue
            }
            let length = CMBlockBufferGetDataLength(block)
            var data = [Float](repeating: 0, count: length / MemoryLayout<Float>.size)
            data.withUnsafeMutableBytes { _ = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: $0.baseAddress!) }
            try body(data)
        }
        if reader.status == .failed {
            throw reader.error ?? CocoaError(.fileReadUnknown)
        }
    }
}
