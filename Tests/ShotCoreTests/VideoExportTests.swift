import AVFoundation
import ImageIO
import Synchronization
import Testing
@testable import ShotCore

@Test func gifSummaryDescribesTheFrameRateWidthAndLengthCap() {
    #expect(VideoExportOptions().gifSummary == "15 fps, up to 720 px wide, first 60 seconds.")
    let full = VideoExportOptions(gifFrameRate: 24, gifWidth: VideoExportOptions.originalWidth)
    #expect(full.gifSummary == "24 fps, full width, first 60 seconds.")
}

@Test func exportOptionsKnowWhenTheyAreAtTheirDefaults() {
    #expect(VideoExportOptions().isDefault)
    #expect(!VideoExportOptions(format: .gif).isDefault)
    #expect(!VideoExportOptions(gifFrameRate: 24).isDefault)
    #expect(!VideoExportOptions(gifWidth: VideoExportOptions.originalWidth).isDefault)
    #expect(!VideoExportOptions(muted: true).isDefault)
    #expect(!VideoExportOptions(speed: 2).isDefault)
}

@Test func gifPlanScalesDownButNeverUp() {
    let range = TrimRange(duration: 2)
    let source = CGSize(width: 1280, height: 720)
    #expect(GIFFramePlan(sourceSize: source, range: range, fps: 12, maxWidth: 720).size == CGSize(width: 720, height: 405))
    #expect(GIFFramePlan(sourceSize: source, range: range, fps: 12, maxWidth: 480).size == CGSize(width: 480, height: 270))
    #expect(GIFFramePlan(sourceSize: source, range: range, fps: 12, maxWidth: nil).size == source)
    #expect(GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: range, fps: 12, maxWidth: 1080).size == CGSize(width: 640, height: 360))
}

@Test(arguments: [10, 12, 15, 24]) func gifFrameDelaysAddUpToTheRightLength(fps: Int) {
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: 10), fps: Double(fps), maxWidth: nil)
    let hundredths = (0..<plan.frameCount).map { plan.delay(ofFrame: $0) * 100 }
    #expect(hundredths.allSatisfy { abs($0 - $0.rounded()) < 1e-9 }, "whole hundredths, as a GIF stores them")
    #expect(abs(hundredths.reduce(0, +) - 1000) < 1e-6, "\(fps) fps plays for 10 s, not 10.5")
}

@Test func gifPlanSamplesTheRangeAtTheSpeed() {
    let range = TrimRange(start: 1, end: 3, duration: 4)
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: range, fps: 10, maxWidth: nil, speed: 2)
    #expect(plan.frameCount == 10)
    #expect(abs(plan.frameDelay - 0.1) < 1e-9)
    #expect(!plan.truncated)
    #expect(plan.sourceTime(ofFrame: 0) == 1)
    #expect(abs(plan.sourceTime(ofFrame: 1) - 1.2) < 1e-9)
    #expect(abs(plan.sourceTime(ofFrame: 9) - 2.8) < 1e-9)

    let normal = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: range, fps: 24, maxWidth: nil)
    #expect(normal.frameCount == 48)
    #expect(abs(normal.sourceTime(ofFrame: 24) - 2) < 1e-9)
}

@Test func gifPlanCapsTheOutputLength() {
    let long = TrimRange(duration: 130)
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: long, fps: 10, maxWidth: nil, speed: 2)
    #expect(plan.truncated)
    #expect(plan.frameCount == 600)
    let fits = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: 110), fps: 10, maxWidth: nil, speed: 2)
    #expect(!fits.truncated)
    #expect(fits.frameCount == 550)
}

@Test func gifPlanAlwaysHasAFrame() {
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: 0.01), fps: 10, maxWidth: nil)
    #expect(plan.frameCount == 1)
}

@Test func gifEstimateSamplesSpreadAcrossTheRange() {
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: 10), fps: 10, maxWidth: nil)
    #expect(plan.sampleFrames(4) == [12, 37, 62, 87])
    #expect(plan.sampleFrames(500).count == 100)
    let single = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: 0.01), fps: 10, maxWidth: nil)
    #expect(single.sampleFrames(4) == [0])
}

@Test func gifEstimateReadsTheFirstFrameAndAPairEveryHalfSecond() {
    func frames(seconds: Double, fps: Double) -> [Int] {
        GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: TrimRange(duration: seconds), fps: fps, maxWidth: nil).estimateFrames
    }
    let long = frames(seconds: 30, fps: 12)
    #expect(long.first == 0 && long.count == 121)
    #expect(zip(long, long.dropFirst()).allSatisfy { $1 - $0 <= 5 }, "no change longer than half a second is missed")
    #expect(frames(seconds: 0.5, fps: 10) == [0, 1, 2, 3, 4])
    #expect(frames(seconds: 0.01, fps: 10) == [0])
}

@Test func cutsShortenTheSizeEstimateAndOutputLength() async throws {
    let range = TrimRange(start: 2, end: 8, duration: 10)
    let cuts = CutList([3..<4, 5..<6])
    var options = VideoExportOptions()
    #expect(options.outputLength(of: range, cuts: cuts) == 4)
    options.speed = 2
    #expect(options.outputLength(of: range, cuts: cuts) == 2)
    let plan = GIFFramePlan(sourceSize: CGSize(width: 640, height: 360), range: range, cuts: cuts, fps: 10, maxWidth: nil, speed: 2)
    #expect(plan.frameCount == 20)
    #expect(plan.sourceTime(ofFrame: 0) == 2)
    #expect(abs(plan.sourceTime(ofFrame: 4) - 2.8) < 1e-9)
    #expect(abs(plan.sourceTime(ofFrame: 7) - 4.4) < 1e-9)
    #expect(abs(plan.sourceTime(ofFrame: 15) - 7) < 1e-9)
}

@Test func mp4EstimateDropsMutedAudioAndSqueezesItWithSpeed() {
    let full = VideoTrimmer.estimatedBytes(videoBitRate: 2_000_000, audioBitRate: 128_000, length: 10, speed: 1, muted: false)
    let muted = VideoTrimmer.estimatedBytes(videoBitRate: 2_000_000, audioBitRate: 128_000, length: 10, speed: 1, muted: true)
    let fast = VideoTrimmer.estimatedBytes(videoBitRate: 2_000_000, audioBitRate: 128_000, length: 10, speed: 2, muted: false)
    #expect(muted < fast && fast < full)
    #expect(abs((fast - muted) * 2 - (full - muted)) <= 1, "twice the speed keeps half the sound")
}

@Test func gifEstimateScalesTheSampleToEveryFrame() {
    #expect(GIFExporter.extrapolate(wholeFrameBytes: 40_000, changeBytes: 1_000, totalFrames: 1) == 40_000)
    let hundred = GIFExporter.extrapolate(wholeFrameBytes: 40_000, changeBytes: 1_000, totalFrames: 100)
    #expect(GIFExporter.extrapolate(wholeFrameBytes: 40_000, changeBytes: 1_000, totalFrames: 101) - hundred == 1_000)
}

extension MediaTests {
    @Test func gifExportUsesTheRangeFrameRateWidthAndSpeed() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = folder.appendingPathComponent("in.mp4")
        let gif = folder.appendingPathComponent("out.gif")
        try await writeSyntheticVideo(to: video, seconds: 4, fps: 30, width: 640, height: 360)

        let result = try await GIFExporter.export(videoURL: video, to: gif, range: TrimRange(start: 1, end: 3, duration: 4), fps: 10, maxWidth: 480, speed: 2)

        let source = try #require(CGImageSourceCreateWithURL(gif as CFURL, nil))
        #expect(CGImageSourceGetCount(source) == 10)
        #expect(result.frameCount == 10)
        #expect(!result.truncated)
        let first = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(first.width == 480)
        #expect(first.height == 270)
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let gifProperties = try #require(properties[kCGImagePropertyGIFDictionary] as? [CFString: Any])
        #expect(abs((gifProperties[kCGImagePropertyGIFDelayTime] as? Double ?? 0) - 0.1) < 0.005)
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: video))
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let third = try #require(CGImageSourceCreateImageAtIndex(source, 2, nil))
        let levels = try [grayLevel(of: first), grayLevel(of: third)]
        let expected = try await [
            grayLevel(of: generator.image(at: CMTime(seconds: 1, preferredTimescale: 600)).image),
            grayLevel(of: generator.image(at: CMTime(seconds: 1.4, preferredTimescale: 600)).image),
        ]
        #expect(abs(levels[0] - expected[0]) <= 6)
        #expect(abs(levels[1] - expected[1]) <= 6)
    }

    @Test func gifExportKeepsTheOriginalWidth() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let video = folder.appendingPathComponent("in.mp4")
        let gif = folder.appendingPathComponent("out.gif")
        try await writeSyntheticVideo(to: video, seconds: 1, fps: 30, width: 640, height: 360)

        let result = try await GIFExporter.export(videoURL: video, to: gif, fps: 24, maxWidth: nil)

        let source = try #require(CGImageSourceCreateWithURL(gif as CFURL, nil))
        #expect(abs(CGImageSourceGetCount(source) - 24) <= 1)
        #expect(result.frameCount == CGImageSourceGetCount(source))
        let first = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(first.width == 640)
        #expect(first.height == 360)
    }

    @Test func mp4ExportCanDropTheAudio() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 3, audio: true)
        let kept = folder.appendingPathComponent("kept.mp4")
        let muted = folder.appendingPathComponent("muted.mp4")

        let range = TrimRange(start: 0.5, end: 2.5, duration: 3)
        try await VideoTrimmer.trim(input, range: range, to: kept)
        let passthrough = try await VideoTrimmer.trim(input, range: range, muted: true, to: muted)

        #expect(passthrough)
        #expect(try await AVURLAsset(url: kept).loadTracks(withMediaType: .audio).count == 1)
        let mutedAsset = AVURLAsset(url: muted)
        #expect(try await mutedAsset.loadTracks(withMediaType: .audio).isEmpty)
        #expect(try await mutedAsset.loadTracks(withMediaType: .video).count == 1)
        #expect(abs(try await mutedAsset.load(.duration).seconds - 2) < 0.1)
    }

    @Test func cancellingARetimedExportWhileItWritesLeavesNoFile() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 20, audio: true)
        let output = folder.appendingPathComponent("fast.mp4")
        let checks = Mutex(0)
        let stopAfterThreeSamples: @Sendable () -> Bool = { checks.withLock { $0 += 1; return $0 > 3 } }

        await #expect(throws: CancellationError.self) {
            try await AVVideoAssembler.mux(video: input, audio: input, to: output, as: .mp4, isCancelled: stopAfterThreeSamples)
        }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func cancellingARetimedExportBeforeItFinishesLeavesNoFile() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 2, audio: true)
        let output = folder.appendingPathComponent("fast.mp4")

        let export = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await VideoTrimmer.trim(input, range: TrimRange(duration: 2), speed: 1.5, to: output)
        }

        await #expect(throws: CancellationError.self) { try await export.value }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func mp4ExportSpeedsUpVideoAndAudio() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 4, audio: true)
        let output = folder.appendingPathComponent("fast.mp4")

        let passthrough = try await VideoTrimmer.trim(input, range: TrimRange(start: 1, end: 4, duration: 4), speed: 1.5, to: output)

        #expect(passthrough)
        let asset = AVURLAsset(url: output)
        #expect(abs(try await asset.load(.duration).seconds - 2) < 0.1)
        let video = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let (size, formats) = try await video.load(.naturalSize, .formatDescriptions)
        #expect(size == CGSize(width: 640, height: 400))
        #expect(formats.map(CMFormatDescriptionGetMediaSubType) == [kCMVideoCodecType_H264])
        let frames = try sampleCount(of: video, in: asset)
        #expect((90...91).contains(frames))
        let audio = try #require(try await asset.loadTracks(withMediaType: .audio).first)
        for track in [video, audio] {
            let segments = try await track.load(.segments)
            #expect(segments.allSatisfy { abs($0.timeMapping.source.duration.seconds - $0.timeMapping.target.duration.seconds) < 0.001 })
        }
        #expect(abs(try await audio.load(.timeRange).duration.seconds - 2) < 0.1)
    }

    @Test func mutedSpeedUpRetimesTheFrames() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 2, audio: false)
        let output = folder.appendingPathComponent("fast.mp4")

        try await VideoTrimmer.trim(input, range: TrimRange(duration: 2), speed: 2, to: output)

        let asset = AVURLAsset(url: output)
        #expect(abs(try await asset.load(.duration).seconds - 1) < 0.1)
        let video = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let segments = try await video.load(.segments)
        #expect(segments.allSatisfy { abs($0.timeMapping.source.duration.seconds - $0.timeMapping.target.duration.seconds) < 0.001 })
        let frames = try sampleCount(of: video, in: asset)
        #expect((60...61).contains(frames))
    }

    @Test func mp4ExportCanChangeTheFileType() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mov")
        try await writeSyntheticVideo(to: folder.appendingPathComponent("tmp.mp4"), seconds: 1, fps: 30, width: 320, height: 240)
        try FileManager.default.moveItem(at: folder.appendingPathComponent("tmp.mp4"), to: input)
        let output = folder.appendingPathComponent("out.mp4")

        try await VideoTrimmer.trim(input, range: TrimRange(duration: 1), to: output, as: .mp4)

        #expect(abs(try await AVURLAsset(url: output).load(.duration).seconds - 1) < 0.1)
    }

    @Test(arguments: [(VideoExportFormat.mp4, 1.0, false), (.mp4, 2.0, false), (.mp4, 1.5, true), (.gif, 2.0, false)])
    func sizeEstimateIsWithinAQuarterOfTheResult(format: VideoExportFormat, speed: Double, muted: Bool) async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.mp4")
        try await writeScreenRecording(to: input, seconds: 6, audio: true)
        let output = folder.appendingPathComponent("out.\(format.fileExtension)")
        let range = TrimRange(start: 1, end: 5.5, duration: 6)

        let estimate: Int
        switch format {
        case .mp4:
            estimate = try await VideoTrimmer.estimatedSize(of: input, range: range, speed: speed, muted: muted)
            try await VideoTrimmer.trim(input, range: range, speed: speed, muted: muted, to: output)
        case .gif:
            estimate = try await GIFExporter.estimatedSize(of: input, range: range, fps: 15, maxWidth: 480, speed: speed)
            try await GIFExporter.export(videoURL: input, to: output, range: range, fps: 15, maxWidth: 480, speed: speed)
        }

        let actual = try #require(try FileManager.default.attributesOfItem(atPath: output.path)[.size] as? Int)
        #expect(abs(Double(estimate) / Double(actual) - 1) <= 0.25, "estimate \(estimate) vs actual \(actual)")
    }
}

private func sampleCount(of track: AVAssetTrack, in asset: AVAsset) throws -> Int {
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
    reader.add(output)
    reader.startReading()
    var count = 0
    while let buffer = output.copyNextSampleBuffer() {
        count += CMSampleBufferGetNumSamples(buffer)
    }
    return count
}
