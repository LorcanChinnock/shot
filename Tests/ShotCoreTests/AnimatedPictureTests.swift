import AVFoundation
import CoreGraphics
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import ShotCore

private let canvas = CGSize(width: 640, height: 360)
private let gray = Color(r: 128, g: 128, b: 128)

private func temp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
}

private func solid(_ color: CGColor, side: Int = 64) throws -> CGImage {
    let context = try #require(CGContext.bitmap(width: side, height: side, format: .sRGB))
    context.setFillColor(color)
    context.fill(CGRect(x: 0, y: 0, width: side, height: side))
    return try #require(context.makeImage())
}

private func animatedGIF(_ frames: [CGImage], delay: Double = 0.5) throws -> Data {
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frames.count, nil))
    for frame in frames {
        CGImageDestinationAddImage(destination, frame, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay, kCGImagePropertyGIFUnclampedDelayTime: delay]] as CFDictionary)
    }
    #expect(CGImageDestinationFinalize(destination))
    return data as Data
}

private func redThenBlue() throws -> Data {
    try animatedGIF([solid(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)), solid(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))])
}

private func color(of image: CGImage, x: Double = 0.5, y: Double = 0.5) -> Color {
    var bytes = [UInt8](repeating: 0, count: 4)
    let context = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: -x * Double(image.width), y: -(1 - y) * Double(image.height), width: Double(image.width), height: Double(image.height)))
    return Color(r: bytes[0], g: bytes[1], b: bytes[2])
}

@Test func onlyAGIFWithMoreThanOneFrameMoves() throws {
    #expect(try AnimatedPicture(data: redThenBlue()) != nil)
    let still = try animatedGIF([solid(CGColor(gray: 0, alpha: 1))])
    #expect(AnimatedPicture(data: still) == nil)
    #expect(try AnnotationImage(fileData: still)?.animation == nil)
    let png = try #require(ImageCodec.data(from: solid(CGColor(gray: 0, alpha: 1)), scale: 1))
    #expect(AnimatedPicture(data: png) == nil)
}

@Test func aSplitCutOrTrimmedGIFCarriesOnFromTheFrameItHadReached() throws {
    let picture = try #require(AnnotationImage(fileData: redThenBlue()))
    let annotation = Annotation(kind: .image(picture, rect: CGRect(x: 0, y: 0, width: 100, height: 100)), color: RGBA(0, 0, 0), lineWidth: 0)
    let (base, id) = Project(source: URL(fileURLWithPath: "/nowhere/base.mp4"), duration: 6, canvasSize: canvas, hasAudio: false)
        .adding(annotation: annotation, at: 0.5, duration: 4)

    let split = try #require(base.splitting(at: 1.25))
    #expect(split.annotationClips.sorted { $0.start < $1.start }.map(\.playedBeforeStart) == [0, 0.75])
    let again = try #require(split.splitting(at: 2))
    #expect(again.annotationClips.sorted { $0.start < $1.start }.map(\.playedBeforeStart) == [0, 0.75, 1.5])

    let headCut = try #require(base.removing(gaps: [0..<1.25]))
    #expect(headCut.annotationClips.map(\.playedBeforeStart) == [0.75])
    let middleCut = try #require(base.removing(gaps: [2..<3]))
    #expect(middleCut.annotationClips.map(\.playedBeforeStart) == [0])

    let trimmed = try #require(base.trimming(clip: id, .start, toTimeline: 1.25))
    #expect(trimmed.annotationClip(id)?.playedBeforeStart == 0.75)
    let pulledBack = try #require(trimmed.trimming(clip: id, .start, toTimeline: 0.5))
    #expect(pulledBack.annotationClip(id)?.playedBeforeStart == 0)
    #expect(picture.animation?.frameIndex(at: -0.25) == 1)

    let saved = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(split))
    #expect(saved == split)
}

@Test func framesFollowTheGIFsDelaysAndLoop() throws {
    let animation = try #require(AnimatedPicture(data: redThenBlue()))
    #expect(animation.duration == 1)
    #expect([0, 0.49, 0.5, 0.99, 1, 1.6].map(animation.frameIndex(at:)) == [0, 0, 1, 1, 0, 1])
}

@Test func longOrLargeAnimationsAreDecodedSmaller() {
    #expect(AnimatedPicture.decodedScale(of: CGSize(width: 200, height: 200), frames: 20) == 1)
    #expect(AnimatedPicture.decodedScale(of: CGSize(width: 2048, height: 1024), frames: 2) == 0.5)
    let long = AnimatedPicture.decodedScale(of: CGSize(width: 800, height: 800), frames: 500)
    #expect(long < 0.4)
    #expect(800 * 800 * long * long * 500 * 4 <= CGFloat(AnimatedPicture.decodedBudgetBytes) * 1.001)
}

@Test func aSavedGIFKeepsMovingAndAnOlderShotSeesItsFirstFrame() throws {
    let picture = try #require(AnnotationImage(fileData: redThenBlue()))
    let saved = try JSONEncoder().encode(picture)
    let reopened = try JSONDecoder().decode(AnnotationImage.self, from: saved)
    #expect(reopened.animation?.delays == [0.5, 0.5])

    struct OlderPicture: Decodable {
        var png: Data
    }
    let still = try JSONDecoder().decode(OlderPicture.self, from: saved)
    let first = try #require(ImageCodec.image(from: still.png))
    #expect(color(of: first).isNear(.red, tolerance: 30))
}

private func block(atLeft left: CGFloat) throws -> CGImage {
    let context = try #require(CGContext.bitmap(width: 100, height: 60, format: .sRGB))
    context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: left, y: 20, width: 20, height: 20))
    return try #require(context.makeImage())
}

@Test func aGIFOfYourOwnKeepsRoomForEveryFrameAndAStillForOlderVersions() throws {
    let folder = try temporaryFolder().appendingPathComponent("Stickers", isDirectory: true)
    let library = StickerLibrary(folder: folder)
    let file = temp("moving.gif")
    defer { try? FileManager.default.removeItem(at: file) }
    try animatedGIF([block(atLeft: 10), block(atLeft: 70)]).write(to: file)

    let id = try library.add(fileAt: file)
    #expect(library.ids() == [id])
    #expect(library.isAnimated(id))
    guard case let .bitmap(still) = library.picture(for: id) else {
        Issue.record("an animated sticker keeps a still PNG")
        return
    }
    #expect(still.width == 80 && still.height == 80, "square around both places the block visits")
    #expect(color(of: still, x: 0.12, y: 0.5).isNear(.red, tolerance: 30))
    let animation = try #require(library.animation(for: id))
    let second = try #require(animation.frame(at: 0.5)?.image)
    #expect(color(of: second, x: 0.88, y: 0.5).isNear(.red, tolerance: 30))

    library.remove(id)
    #expect(library.ids().isEmpty && !library.isAnimated(id))
}

extension CompositingMediaTests {
    @Test func aSplitGIFDrawsTheSameFramesAsBeforeTheSplit() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        try await writeSolidVideo(to: base, color: gray, size: canvas, seconds: 3)
        let picture = try #require(AnnotationImage(fileData: redThenBlue()))
        let annotation = Annotation(kind: .image(picture, rect: CGRect(x: 220, y: 80, width: 200, height: 200)), color: RGBA(0, 0, 0), lineWidth: 0)
        let whole = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: annotation, at: 0, duration: 3).project
        let split = try #require(whole.splitting(at: 0.75))
        let built = try await CompositionBuilder.build(split)
        let generator = AVAssetImageGenerator(asset: built.asset)
        generator.videoComposition = built.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        for (time, wanted) in [(0.2, Color.red), (0.85, .blue), (1.2, .red), (1.7, .blue)] {
            let seen = color(of: try await generator.image(at: CMTime(seconds: time, preferredTimescale: 600)).image)
            #expect(seen.isNear(wanted, tolerance: 50), "at \(time): \(seen)")
        }
    }

    @Test func aGIFPlaysTheSameInPreviewMP4AndGIFFromWhenItAppears() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4"), gif = temp("out.gif")
        defer { [base, output, gif].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: gray, size: canvas, seconds: 3)
        let picture = try #require(AnnotationImage(fileData: redThenBlue()))
        let annotation = Annotation(kind: .image(picture, rect: CGRect(x: 220, y: 80, width: 200, height: 200)), color: RGBA(0, 0, 0), lineWidth: 0)
        let project = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: annotation, at: 0.5, duration: 2.5).project

        let times = [0.2, 0.7, 1.2, 1.7, 2.2]
        let expected: [Color] = [gray, .red, .blue, .red, .blue]

        let built = try await CompositionBuilder.build(project)
        let generator = AVAssetImageGenerator(asset: built.asset)
        generator.videoComposition = built.videoComposition
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        try await ProjectExporter.export(project, to: output)
        try await VideoExportPlan.compositeGIF(project, fps: 10, maxWidth: canvas.width, speed: 1).run(to: gif)
        let frames = try #require(CGImageSourceCreateWithURL(gif as CFURL, nil))

        for (time, wanted) in zip(times, expected) {
            let preview = color(of: try await generator.image(at: CMTime(seconds: time, preferredTimescale: 600)).image)
            let mp4 = try await pixel(in: output, at: time, x: 0.5, y: 0.5)
            let exported = color(of: try #require(CGImageSourceCreateImageAtIndex(frames, Int((time * 10).rounded()), nil)))
            #expect(preview.isNear(wanted, tolerance: 50), "preview at \(time): \(preview)")
            #expect(mp4.isNear(wanted, tolerance: 50), "MP4 at \(time): \(mp4)")
            #expect(exported.isNear(wanted, tolerance: 50), "GIF at \(time): \(exported)")
        }
    }
}
