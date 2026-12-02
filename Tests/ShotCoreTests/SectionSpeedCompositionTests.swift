import AVFoundation
import Testing
@testable import ShotCore

private func temp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
}

private func frequency(of asset: AVAsset, from start: Double, to end: Double) async throws -> Double {
    let track = try #require(try await asset.loadTracks(withMediaType: .audio).first)
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false, AVNumberOfChannelsKey: 1, AVSampleRateKey: 44100,
    ])
    reader.add(output)
    reader.startReading()
    var samples: [Float] = []
    var first = 0.0
    while let buffer = output.copyNextSampleBuffer(), let data = buffer.dataBuffer {
        if samples.isEmpty {
            first = buffer.presentationTimeStamp.seconds
        }
        var floats = [Float](repeating: 0, count: CMBlockBufferGetDataLength(data) / 4)
        CMBlockBufferCopyDataBytes(data, atOffset: 0, dataLength: floats.count * 4, destination: &floats)
        samples += floats
    }
    let window = samples[Int((start - first) * 44100) ..< Int((end - first) * 44100)]
    let crossings = zip(window, window.dropFirst()).count { ($0 < 0) != ($1 < 0) }
    return Double(crossings) / 2 / (end - start)
}

extension CompositingMediaTests {
    @Test func aSpeededUpSectionIsShorterInTheCompositionAndKeepsTheRestInPlace() async throws {
        let source = temp("recording.mp4")
        defer { try? FileManager.default.removeItem(at: source) }
        try await writeTimedRecording(to: source, seconds: 8)
        let project = Project(source: source, duration: 8, canvasSize: CGSize(width: 320, height: 240), hasAudio: true)
        let fast = try #require(project.setting(speed: 2, over: 2 ..< 6)).project
        let built = try await CompositionBuilder.build(fast)
        #expect(abs(built.duration - 6) < 0.05)
        for type in [AVMediaType.video, .audio] {
            let track = try #require(try await built.asset.loadTracks(withMediaType: type).first)
            let range = try await track.load(.timeRange)
            #expect(abs(range.duration.seconds - 6) < 0.1, "the \(type.rawValue) track is as long as the timeline")
            let segments = try await track.load(.segments)
            #expect(segments.count == 3)
            let sped = try #require(segments.first { $0.timeMapping.target.start.seconds > 1.9 && $0.timeMapping.target.start.seconds < 2.1 })
            #expect(abs(sped.timeMapping.source.duration.seconds / sped.timeMapping.target.duration.seconds - 2) < 0.01)
        }
    }

    @Test(arguments: [(0.5, 12.0, 2.5, 3.5), (4.0, 5.0, 2.55, 2.7)])
    func aSlowerOrMuchFasterSectionHasTheRightLengthAndKeepsItsPitch(speed: Double, length: Double, from: Double, to: Double) async throws {
        let source = temp("recording.mp4"), output = temp("out.mp4")
        defer { [source, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeTimedRecording(to: source, seconds: 8)
        let project = Project(source: source, duration: 8, canvasSize: CGSize(width: 320, height: 240), hasAudio: true)
        let changed = try #require(project.setting(speed: speed, over: 2 ..< 6)).project
        try await ProjectExporter.export(changed, to: output)
        let asset = AVURLAsset(url: output)
        #expect(abs(try await asset.load(.duration).seconds - length) < 0.25)
        let pitch = try await frequency(of: asset, from: from, to: to)
        #expect(abs(pitch - 440) < 60, "at \(speed)x the sound is heard at \(pitch) Hz")
    }

    @Test func aSpeededUpSectionExportsWithItsPictureAndSoundInTheRightPlace() async throws {
        let source = temp("recording.mp4"), output = temp("out.mp4")
        defer { [source, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeTimedRecording(to: source, seconds: 8)
        let project = Project(source: source, duration: 8, canvasSize: CGSize(width: 320, height: 240), hasAudio: true)
        let fast = try #require(project.setting(speed: 2, over: 2 ..< 6)).project
        try await ProjectExporter.export(fast, to: output)

        let asset = AVURLAsset(url: output)
        #expect(abs(try await asset.load(.duration).seconds - 6) < 0.2)
        for (timeline, sourceTime) in [(1.0, 1.0), (3.0, 4.0), (5.0, 7.0)] {
            let level = try await pixel(in: output, at: timeline, x: 0.5, y: 0.5).r
            #expect(abs(Double(level) - sourceTime * 30) < 14, "at \(timeline) s the picture is from \(sourceTime) s")
        }
        let pitch = try await frequency(of: asset, from: 3.1, to: 3.4)
        #expect(abs(pitch - 440) < 40, "sound in a faster section keeps its pitch, heard at \(pitch) Hz")
        let levels = try await audioLevels(of: asset)
        for (timeline, loud) in [(0.5, true), (1.5, false), (2.25, true), (2.75, false), (3.25, true), (3.75, false), (4.5, true), (5.5, false)] {
            let level = levels[Int(timeline * 4)] ?? 0
            #expect(loud ? level > 0.03 : level < 0.01, "sound at \(timeline) s")
        }
    }
}
