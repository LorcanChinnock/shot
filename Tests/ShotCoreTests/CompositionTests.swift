import AVFoundation
import CoreImage
import ImageIO
import Testing
@testable import ShotCore

private let canvas = CGSize(width: 640, height: 360)

private func endedAfterTheirCancel(_ events: [RequestLog.Event]) -> [RequestLog.Event] {
    var open: [Double] = []
    var cancelled = false
    var late: [RequestLog.Event] = []
    for event in events {
        switch event {
        case let .started(time):
            open.append(time)
        case .cancelAll:
            open = []
            cancelled = true
        case let .finished(time), let .cancelled(time), let .failed(time):
            if let index = open.firstIndex(of: time) {
                open.remove(at: index)
            } else if cancelled {
                late.append(event)
            }
        }
    }
    return late
}

private func temp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
}

private let landedFrameTimeout: Duration = .seconds(2)
private let landedFramePollInterval: Duration = .milliseconds(20)

extension CompositingMediaTests {
    @Test func anOverlayDrawsOverTheRecordingOnlyWhileItIsThere() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 4)
        try await writeSolidVideo(to: top, color: .green, size: canvas, seconds: 1)

        var project = Project(source: base, duration: 4, canvasSize: canvas, hasAudio: false)
        let (imported, id) = try #require(project.importing(ImportedMedia(source: top, duration: 1, size: canvas, hasAudio: false), at: 2))
        project = try #require(imported.setting(transform: ClipTransform(scale: 0.5), of: id))
        try await ProjectExporter.export(project, to: output)

        let track = try #require(try await AVURLAsset(url: output).loadTracks(withMediaType: .video).first)
        #expect(try await track.load(.naturalSize) == canvas)
        #expect(abs(try await AVURLAsset(url: output).load(.duration).seconds - 4) < 0.2)
        #expect(try await pixel(in: output, at: 1, x: 0.5, y: 0.5).isNear(.red), "before the overlay")
        #expect(try await pixel(in: output, at: 2.5, x: 0.5, y: 0.5).isNear(.green), "the overlay's middle")
        #expect(try await pixel(in: output, at: 2.5, x: 0.05, y: 0.05).isNear(.red), "outside the half-size overlay")
        #expect(try await pixel(in: output, at: 3.5, x: 0.5, y: 0.5).isNear(.red), "after the overlay")
    }

    @Test(arguments: [(Int32(60), false), (Int32(120), true)])
    func aFastRetinaRecordingExportsAsHEVCAtEveryFrame(fps: Int32, recordedAsHEVC: Bool) async throws {
        let source = temp("source.mp4"), output = temp("out.mp4")
        defer { [source, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        let size = CGSize(width: 3024, height: 1964)
        try await writeSyntheticVideo(to: source, seconds: 1, fps: fps, width: Int(size.width), height: Int(size.height), codec: recordedAsHEVC ? .hevc : .h264)
        try await ProjectExporter.export(Project(source: source, duration: 1, canvasSize: size, hasAudio: false), to: output)

        let track = try #require(try await AVURLAsset(url: output).loadTracks(withMediaType: .video).first)
        let format = try #require(try await track.load(.formatDescriptions).first)
        #expect(CMFormatDescriptionGetMediaSubType(format) == kCMVideoCodecType_HEVC)
        #expect(abs(try await track.load(.nominalFrameRate) - Float(fps)) < 1)
    }

    @Test func anImportPastTheEndExtendsTheVideoOverBlack() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 2)
        try await writeSolidVideo(to: top, color: .blue, size: canvas, seconds: 1)
        let project = try #require(Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 1, size: canvas, hasAudio: false), at: 3)).project
        try await ProjectExporter.export(project, to: output)

        #expect(abs(try await AVURLAsset(url: output).load(.duration).seconds - 4) < 0.2)
        #expect(try await pixel(in: output, at: 1, x: 0.5, y: 0.5).isNear(.red))
        #expect(try await pixel(in: output, at: 2.5, x: 0.5, y: 0.5).isNear(.black), "the gap shows the background")
        #expect(try await pixel(in: output, at: 3.5, x: 0.5, y: 0.5).isNear(.blue))
    }

    @Test func aLaterTrackIsOnTopAndOpacityShowsWhatIsUnderIt() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 2)
        try await writeSolidVideo(to: top, color: .blue, size: canvas, seconds: 2)
        let (imported, id) = try #require(Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 2, size: canvas, hasAudio: false), at: 0))
        let project = try #require(imported.setting(transform: ClipTransform(opacity: 0.5), of: id))
        try await ProjectExporter.export(project, to: output)
        let mixed = try await pixel(in: output, at: 1, x: 0.5, y: 0.5)
        #expect(mixed.r > 80 && mixed.r < 180 && mixed.b > 80 && mixed.b < 180, "half red, half blue, got \(mixed)")
    }

    @Test func aRotatedFileIsDrawnUpright() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .black, size: canvas, seconds: 2)
        try await writeSolidVideo(to: top, color: .red, corner: .green, size: CGSize(width: 320, height: 180), seconds: 2, rotated: true)
        let media = ImportedMedia(source: top, duration: 2, size: CGSize(width: 180, height: 320), hasAudio: false)
        let project = try #require(Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false).importing(media, at: 0)).project
        try await ProjectExporter.export(project, to: output)
        #expect(try await pixel(in: output, at: 1, x: 0.5, y: 0.5).isNear(.red))
        #expect(try await pixel(in: output, at: 1, x: 0.64, y: 0.05).isNear(.green), "marker at the top right")
        #expect(try await pixel(in: output, at: 1, x: 0.36, y: 0.05).isNear(.red), "not the top left")
        #expect(try await pixel(in: output, at: 1, x: 0.1, y: 0.5).isNear(.black), "pillarbox")
    }

    @Test func soundIsMixedAtItsVolumeAndExtendsTheTimeline() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeScreenRecording(to: base, seconds: 2, audio: true)
        let music = temp("tone.mp4")
        defer { try? FileManager.default.removeItem(at: music) }
        try await writeScreenRecording(to: music, seconds: 3, audio: true)
        var project = Project(source: base, duration: 2, canvasSize: CGSize(width: 640, height: 400), hasAudio: true)
        let (imported, id) = try #require(project.importing(ImportedMedia(source: music, duration: 3, size: nil, hasAudio: true), at: 1))
        project = try #require(imported.setting(volume: 0.5, of: id))
        try await ProjectExporter.export(project, to: output)
        let exported = AVURLAsset(url: output)
        #expect(abs(try await exported.load(.duration).seconds - 4) < 0.3)
        #expect(try await !exported.loadTracks(withMediaType: .audio).isEmpty)
    }

    @Test func aCompositionExportsAsAGIFAtTheCanvasSizeAndEstimatesItsSize() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.gif")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 1)
        try await writeSolidVideo(to: top, color: .green, size: canvas, seconds: 1)
        let project = try #require(Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 1, size: canvas, hasAudio: false), at: 1)).project
        let built = try await CompositionBuilder.build(project)
        let result = try await GIFExporter.export(composition: built, to: output, fps: 10, maxWidth: 320)
        #expect(result.frameCount == 20)
        let source = try #require(CGImageSourceCreateWithURL(output as CFURL, nil))
        #expect(CGImageSourceGetCount(source) == 20)
        let first = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil)), last = try #require(CGImageSourceCreateImageAtIndex(source, 19, nil))
        #expect(first.width == 320 && first.height == 180)
        let (a, b) = (try average(first), try average(last))
        #expect(a.isNear(.red, tolerance: 90) && b.isNear(.green, tolerance: 90), "first \(a) last \(b)")
        let estimate = try await GIFExporter.estimatedSize(of: built, fps: 10, maxWidth: 320)
        #expect(estimate > 0)
    }

    private func average(_ image: CGImage) throws -> Color {
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Color(r: bytes[0], g: bytes[1], b: bytes[2])
    }

    @Test func aCompositedClipKeepsItsColours() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        for color in [Color(r: 200, g: 80, b: 40), Color(r: 40, g: 160, b: 220), Color(r: 128, g: 128, b: 128)] {
            try await writeSolidVideo(to: base, color: color, size: canvas, seconds: 1)
            let plain = Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)
            let project = try #require(plain.setting(transform: ClipTransform(scale: 1.001), of: plain.main.clips[0].id))
            try await ProjectExporter.export(project, to: output)
            let before = try await pixel(in: base, at: 0.5, x: 0.5, y: 0.5)
            let after = try await pixel(in: output, at: 0.5, x: 0.5, y: 0.5)
            #expect(before.isNear(after, tolerance: 20), "source \(before) became \(after)")
            try? FileManager.default.removeItem(at: base)
        }
    }

    @Test func anAnnotationShowsOnlyWhileItsClipDoes() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 3)
        let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 160, y: 90, width: 320, height: 180)), color: RGBA(0, 0, 0), fill: RGBA(1, 0, 0), lineWidth: 2)
        let project = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: box, at: 1, duration: 1).project
        try await ProjectExporter.export(project, to: output)
        #expect(try await pixel(in: output, at: 0.5, x: 0.5, y: 0.5).isNear(Color(r: 128, g: 128, b: 128)), "before")
        #expect(try await pixel(in: output, at: 1.5, x: 0.5, y: 0.5).isNear(.red), "during")
        #expect(try await pixel(in: output, at: 1.5, x: 0.05, y: 0.05).isNear(Color(r: 128, g: 128, b: 128)), "outside the box")
        #expect(try await pixel(in: output, at: 2.5, x: 0.5, y: 0.5).isNear(Color(r: 128, g: 128, b: 128)), "after")
    }

    @Test func aHighlightBlendsWithTheVideoUnderIt() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .blue, size: canvas, seconds: 2)
        let marker = Annotation(kind: .highlight(CGRect(x: 160, y: 90, width: 320, height: 180)), color: RGBA(1, 1, 0), lineWidth: 2)
        let project = Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false).adding(annotation: marker, at: 0, duration: 2).project
        try await ProjectExporter.export(project, to: output)
        let inside = try await pixel(in: output, at: 1, x: 0.5, y: 0.5)
        #expect(inside.r < 80 && inside.g < 80 && inside.b < 140, "multiplied, got \(inside)")
        #expect(try await pixel(in: output, at: 1, x: 0.05, y: 0.05).isNear(.blue))
    }

    @Test func aSpotlightDimsOnlyThePicturesUnderIt() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), over = temp("over.mp4"), under = temp("under.mp4")
        defer { [base, top, over, under].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 2)
        try await writeSolidVideo(to: top, color: .green, size: canvas, seconds: 2)
        let spotlight = Annotation(kind: .spotlight(CGRect(x: 0, y: 0, width: 64, height: 36), style: SpotlightStyle()), color: RGBA(0, 0, 0), lineWidth: 2)
        let annotated = Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false).adding(annotation: spotlight, at: 0, duration: 2).project
        let (imported, id) = try #require(annotated.importing(ImportedMedia(source: top, duration: 2, size: canvas, hasAudio: false), at: 0))
        let project = try #require(imported.setting(transform: ClipTransform(scale: 0.5), of: id))
        try await ProjectExporter.export(project, to: over)
        #expect(try await pixel(in: over, at: 1, x: 0.5, y: 0.5).isNear(.green), "the picture is over the spotlight")
        let dimmedRed = try await pixel(in: over, at: 1, x: 0.9, y: 0.9)
        #expect(dimmedRed.r < 200 && !dimmedRed.isNear(.red, tolerance: 30), "the recording under it is dimmed, got \(dimmedRed)")

        try await ProjectExporter.export(try #require(project.moving(clip: id, .toBack)), to: under)
        let dimmedGreen = try await pixel(in: under, at: 1, x: 0.5, y: 0.5)
        #expect(!dimmedGreen.isNear(.green, tolerance: 30), "under the spotlight it's dimmed too, got \(dimmedGreen)")
    }

    @Test func liveAnnotationsReplaceTheProjectsWhileTheyAreSet() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 2)
        let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 160, y: 90, width: 320, height: 180)), color: RGBA(0, 0, 0), fill: RGBA(1, 0, 0), lineWidth: 2)
        let (project, id) = Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false).adding(annotation: box, at: 0, duration: 2)
        let built = try await CompositionBuilder.build(project)
        let generator = AVAssetImageGenerator(asset: built.asset)
        generator.videoComposition = built.videoComposition
        func center(at seconds: Double) async throws -> Color {
            let image = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image
            var bytes = [UInt8](repeating: 0, count: 4)
            let context = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: -Double(image.width) / 2, y: -Double(image.height) / 2, width: Double(image.width), height: Double(image.height)))
            return Color(r: bytes[0], g: bytes[1], b: bytes[2])
        }
        #expect(try await center(at: 0.2).isNear(.red))
        var green = try #require(project.annotationClip(id))
        green.annotation.fill = RGBA(60.0 / 255, 200.0 / 255, 90.0 / 255)
        built.live.set(hidden: [id], drawn: [green])
        let seen = try await center(at: 0.8)
        #expect(seen.isNear(.green, tolerance: 90), "got \(seen)")
        built.live.set(hidden: [id], drawn: [])
        #expect(try await center(at: 1.4).isNear(Color(r: 128, g: 128, b: 128)))
        built.live.clear()
        #expect(try await center(at: 1.95).isNear(.red))
    }

    @Test func keyframedOpacityFadesAnOverlayInOverTime() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 3)
        try await writeSolidVideo(to: top, color: .blue, size: canvas, seconds: 3)
        let (imported, id) = try #require(Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 3, size: canvas, hasAudio: false), at: 0))
        var faded = imported
        for track in faded.tracks.indices {
            for index in faded.tracks[track].clips.indices where faded.tracks[track].clips[index].id == id {
                faded.tracks[track].clips[index].animation.opacity = [Keyframe(time: 0, value: 0, easing: .easeOut), Keyframe(time: 0.5, value: 1)]
            }
        }
        try await ProjectExporter.export(faded, to: output)
        let start = try await pixel(in: output, at: 0.02, x: 0.5, y: 0.5)
        #expect(start.isNear(.red, tolerance: 70), "starts as the recording, got \(start)")
        let after = try await pixel(in: output, at: 1.5, x: 0.5, y: 0.5)
        #expect(after.isNear(.blue), "then the overlay, got \(after)")
        let middle = try await pixel(in: output, at: 0.25, x: 0.5, y: 0.5)
        #expect(middle.r > 40 && middle.b > 40, "in between it's both, got \(middle)")
    }

    @Test func aKeyframedAnnotationMovesAcrossTheFrame() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 3)
        let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 20, y: 140, width: 80, height: 80)), color: RGBA(0, 0, 0), fill: RGBA(1, 0, 0), lineWidth: 2)
        var (project, id) = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: box, at: 0, duration: 3)
        project = try #require(project.togglingKeyframe(.position, ofClip: id, at: 0))
        var values = try #require(project.values(ofClip: id, at: 3))
        values.position = CGSize(width: 400, height: 0)
        project = try #require(project.setting(values: values, ofClip: id, at: 3))
        try await ProjectExporter.export(project, to: output)
        let gray = Color(r: 128, g: 128, b: 128)
        #expect(try await pixel(in: output, at: 0.1, x: 60 / 640, y: 0.5).isNear(.red), "starts at the left")
        #expect(try await pixel(in: output, at: 0.1, x: 460 / 640, y: 0.5).isNear(gray))
        #expect(try await pixel(in: output, at: 2.9, x: 460 / 640, y: 0.5).isNear(.red), "ends at the right")
        #expect(try await pixel(in: output, at: 2.9, x: 60 / 640, y: 0.5).isNear(gray))
    }

    @Test func aRotatedAnnotationTurnsAboutItsCentre() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 2)
        let bar = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 220, y: 160, width: 200, height: 40)), color: RGBA(0, 0, 0), fill: RGBA(1, 0, 0), lineWidth: 1)
        var (project, id) = Project(source: base, duration: 2, canvasSize: canvas, hasAudio: false).adding(annotation: bar, at: 0, duration: 2)
        var values = try #require(project.values(ofClip: id, at: 1))
        values.rotation = .pi / 2
        project = try #require(project.setting(values: values, ofClip: id, at: 1))
        try await ProjectExporter.export(project, to: output)
        let gray = Color(r: 128, g: 128, b: 128)
        #expect(try await pixel(in: output, at: 1, x: 0.5, y: 0.5 - 80 / 360).isNear(.red), "above the centre, where the tall bar reaches")
        #expect(try await pixel(in: output, at: 1, x: 0.5 + 80 / 640, y: 0.5).isNear(gray), "no longer to the side")
    }

    @Test func aStyledClipExportsWithRoundedCornersAndAShadowBelowIt() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 1)
        try await writeSolidVideo(to: top, color: .green, size: canvas, seconds: 1)
        let (imported, id) = try #require(Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 1, size: canvas, hasAudio: false), at: 0))
        var project = try #require(imported.setting(transform: ClipTransform(scale: 0.5), of: id))
        project = try #require(project.setting(cornerRadius: 80, of: id))
        project = try #require(project.setting(style: ObjectStyle(shadow: ShadowPreset.float.shadow(scale: 1)), of: id))
        try await ProjectExporter.export(project, to: output)
        #expect(try await pixel(in: output, at: 0.5, x: 0.5, y: 0.5).isNear(.green))
        let clear = try await pixel(in: output, at: 0.5, x: 0.05, y: 0.5)
        #expect(try await pixel(in: output, at: 0.5, x: 162 / 640, y: 92 / 360).isNear(clear, tolerance: 20), "the rounded corner shows what's under it")
        let above = try await pixel(in: output, at: 0.5, x: 0.5, y: 78 / 360), below = try await pixel(in: output, at: 0.5, x: 0.5, y: 282 / 360)
        #expect(above.isNear(clear, tolerance: 4), "nothing above, got \(above) by \(clear)")
        #expect(Int(below.r) < Int(clear.r) - 8, "a shadow below, got \(below) by \(clear)")
    }

    @Test func aStyledAnnotationCastsItsShadowInTheVideo() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 1)
        var box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 220, y: 130, width: 200, height: 100)), color: RGBA(1, 1, 1), fill: RGBA(1, 1, 1), lineWidth: 2)
        box.style = ObjectStyle(shadow: ShadowPreset.float.shadow(scale: 1))
        let project = Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false).adding(annotation: box, at: 0, duration: 1).project
        try await ProjectExporter.export(project, to: output)
        let above = try await pixel(in: output, at: 0.5, x: 0.5, y: 118 / 360), below = try await pixel(in: output, at: 0.5, x: 0.5, y: 242 / 360)
        #expect(Int(below.r) < Int(above.r) - 8, "darker below than above, got \(below) and \(above)")
    }

    @Test func volumeKeyframesBecomeRampsInTheAudioMix() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        try await writeScreenRecording(to: base, seconds: 2, audio: true)
        var project = Project(source: base, duration: 2, canvasSize: CGSize(width: 640, height: 400), hasAudio: true)
        let sound = project.tracks[1].clips[0].id
        project = try #require(project.togglingKeyframe(.volume, ofClip: sound, at: 0))
        var values = try #require(project.values(ofClip: sound, at: 2))
        values.volume = 0
        project = try #require(project.setting(values: values, ofClip: sound, at: 2))
        let mix = try #require(try await CompositionBuilder.build(project).audioMix)
        let parameters = try #require(mix.inputParameters.first)
        var from: Float = 0, to: Float = 0
        var range = CMTimeRange.zero
        #expect(parameters.getVolumeRamp(for: CMTime(seconds: 1, preferredTimescale: 600), startVolume: &from, endVolume: &to, timeRange: &range))
        #expect(from < 1 && from > 0.3 && to < from, "halfway down, got \(from) to \(to)")
        #expect(range.duration.seconds <= 0.11)
    }

    @Test func aStyledClipKeepsItsCornersAndShadowWhileItsScaleIsKeyframed() async throws {
        let base = temp("base.mp4"), top = temp("top.mp4"), output = temp("out.mp4")
        defer { [base, top, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: Color(r: 128, g: 128, b: 128), size: canvas, seconds: 3)
        try await writeSolidVideo(to: top, color: .green, size: canvas, seconds: 3)
        let (imported, id) = try #require(Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 3, size: canvas, hasAudio: false), at: 0))
        var project = try #require(imported.setting(transform: ClipTransform(scale: 0.5), of: id))
        project = try #require(project.setting(cornerRadius: 80, of: id))
        project = try #require(project.setting(style: ObjectStyle(shadow: ShadowPreset.float.shadow(scale: 1)), of: id))
        project = try #require(project.togglingKeyframe(.scale, ofClip: id, at: 0))
        var values = try #require(project.values(ofClip: id, at: 2))
        values.scale = 1
        project = try #require(project.setting(values: values, ofClip: id, at: 2))
        try await ProjectExporter.export(project, to: output)

        let clear = try await pixel(in: output, at: 0, x: 0.05, y: 0.5)
        #expect(!clear.isNear(.green), "the side shows what's under it, got \(clear)")
        #expect(try await pixel(in: output, at: 0, x: 0.5, y: 0.5).isNear(.green))
        #expect(try await pixel(in: output, at: 0, x: 162 / 640, y: 92 / 360).isNear(clear, tolerance: 20), "a rounded corner")
        let below = try await pixel(in: output, at: 0, x: 0.5, y: 282 / 360)
        #expect(Int(below.r) < Int(clear.r) - 8, "a shadow below, got \(below) by \(clear)")
        #expect(try await pixel(in: output, at: 2.5, x: 0.05, y: 0.5).isNear(.green))
        let corner = try await pixel(in: output, at: 2.5, x: 2 / 640, y: 2 / 360)
        #expect(corner.isNear(clear, tolerance: 20), "the corner shows what's under it, got \(corner) by \(clear)")
    }

    @Test func aDrawOnRevealDrawsALineFromItsStart() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        let gray = Color(r: 128, g: 128, b: 128)
        try await writeSolidVideo(to: base, color: gray, size: canvas, seconds: 3)
        let line = Annotation(kind: .line(from: CGPoint(x: 40, y: 180), to: CGPoint(x: 600, y: 180)), color: RGBA(1, 0, 0), lineWidth: 20)
        var (project, id) = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: line, at: 0, duration: 3)
        project = try #require(project.setting(EdgeAnimation(preset: .drawOn, length: 1.8), on: .entrance, ofClip: id))
        try await ProjectExporter.export(project, to: output)

        #expect(try await pixel(in: output, at: 0, x: 0.5, y: 0.5).isNear(gray), "nothing at first")
        #expect(try await pixel(in: output, at: 0.9, x: 80 / 640, y: 0.5).isNear(.red), "its start, halfway")
        #expect(try await pixel(in: output, at: 0.9, x: 560 / 640, y: 0.5).isNear(gray), "not yet its end")
        #expect(try await pixel(in: output, at: 2.5, x: 80 / 640, y: 0.5).isNear(.red), "its start, once drawn")
        #expect(try await pixel(in: output, at: 2.5, x: 560 / 640, y: 0.5).isNear(.red), "its end, once drawn")
    }

    @Test func aClipWithNoPictureSaysWhichFile() async throws {
        let sound = temp("sound.mp4")
        defer { try? FileManager.default.removeItem(at: sound) }
        try await writeScreenRecording(to: sound, seconds: 1, audio: true, video: false)
        let project = Project(source: sound, duration: 1, canvasSize: canvas, hasAudio: true)

        let error = await #expect(throws: CompositionBuilder.BuildError.self) { try await CompositionBuilder.build(project) }
        #expect(error?.errorDescription == "\(sound.lastPathComponent) has no video to show")
    }

    @Test func aProjectRefusesAFileTypeItCantWrite() async throws {
        let base = temp("base.mp4"), output = temp("out.gif")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 1)
        let project = Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)

        await #expect(throws: ProjectExporter.ExportError.unsupportedFileType) {
            try await ProjectExporter.export(project, to: output, as: AVFileType("com.compuserve.gif"))
        }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func aMonoRecordingExportsAsLoudAsItWasRecorded() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeTimedRecording(to: base, seconds: 2)
        let recorded = try await audioLevels(of: AVURLAsset(url: base))

        try await ProjectExporter.export(Project(source: base, duration: 2, canvasSize: CGSize(width: 320, height: 240), hasAudio: true), to: output)

        let exported = try await audioLevels(of: AVURLAsset(url: output))
        let loudest = try #require(recorded.max { $0.value < $1.value })
        let same = try #require(exported[loudest.key])
        #expect(abs(same - loudest.value) < loudest.value * 0.1, "recorded at \(loudest.value), exported at \(same)")
    }

    @Test(arguments: [37_800.0, 96_000])
    func soundRecordedAtARateAACCannotStoreStillExports(sampleRate: Double) async throws {
        let base = temp("base.mp4"), sound = temp("sound.caf"), output = temp("out.mp4")
        defer { [base, sound, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 1)
        try writeTone(to: sound, sampleRate: sampleRate, seconds: 1)
        var project = Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)
        project.tracks.append(Track(kind: .audio, clips: [Clip(source: sound, sourceDuration: 1)]))

        try await ProjectExporter.export(project, to: output)

        let levels = try await audioLevels(of: AVURLAsset(url: output))
        #expect(try #require(levels[2]) > 0.05)
    }

    @Test func anEditWithAnEmptySoundLaneStillExports() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 1)
        var project = Project(source: base, duration: 1, canvasSize: canvas, hasAudio: false)
        project.tracks.append(Track(kind: .audio, clips: []))

        try await ProjectExporter.export(project, to: output)

        #expect(try await pixel(in: output, at: 0.5, x: 0.5, y: 0.5).isNear(.red))
    }

    @Test func anExportShowsTheSameFramesAsThePreviewAcrossCutsSpeedsAndGaps() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        let size = CGSize(width: 320, height: 240)
        try await writeSyntheticVideo(to: base, seconds: 2, fps: 30, width: 320, height: 240)
        func clip(from start: Double, to end: Double, at time: Double, speed: Double = 1) -> Clip {
            var clip = Clip(source: base, sourceDuration: 2, sourceStart: start, sourceEnd: end, start: time, size: size)
            clip.speed = speed
            return clip
        }
        var project = Project(source: base, duration: 2, canvasSize: size, hasAudio: false)
        let main = try #require(project.tracks.firstIndex { $0.kind != .audio })
        project.tracks[main].clips = [
            clip(from: 1.213, to: 1.607, at: 0), clip(from: 0.111, to: 0.911, at: 0.394, speed: 2), clip(from: 1.5, to: 1.9, at: 1.1), clip(from: 0.35, to: 0.55, at: 1.5, speed: 0.5),
        ]

        try await ProjectExporter.export(project, to: output)

        let preview = try await CompositionBuilder.build(project)
        let previewed = AVAssetImageGenerator(asset: preview.asset), exported = AVAssetImageGenerator(asset: AVURLAsset(url: output))
        previewed.videoComposition = preview.videoComposition
        for generator in [previewed, exported] {
            generator.requestedTimeToleranceBefore = .zero
            generator.requestedTimeToleranceAfter = .zero
        }
        let frames = Int((project.duration * 30).rounded(.down))
        for frame in 0..<frames {
            let time = CMTime(value: CMTimeValue(frame), timescale: 30)
            let wanted = try centreGray(of: try await previewed.image(at: time).image), got = try centreGray(of: try await exported.image(at: time).image)
            #expect(abs(wanted - got) <= 2, "frame \(frame): previewed \(wanted), exported \(got)")
        }
    }

    @Test(.timeLimit(.minutes(1)), arguments: [0.0, 0.5])
    func aRecordingThatCannotBeReadFailsAndLeavesNoFile(damagedFrom start: Double) async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSyntheticVideo(to: base, seconds: 2, fps: 30, width: 320, height: 240)
        try damageFrames(of: base, from: start)

        await #expect(throws: (any Error).self) {
            try await ProjectExporter.export(Project(source: base, duration: 2, canvasSize: CGSize(width: 320, height: 240), hasAudio: false), to: output)
        }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func aCancelledExportStopsAndLeavesNoFile() async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 6)
        let (begun, started) = AsyncStream.makeStream(of: Void.self)
        let export = Task {
            try await ProjectExporter.export(Project(source: base, duration: 6, canvasSize: canvas, hasAudio: false), to: output) { _ in started.yield() }
        }
        for await _ in begun { break }
        export.cancel()

        await #expect(throws: CancellationError.self) { try await export.value }
        #expect(!FileManager.default.fileExists(atPath: output.path))
    }

    @Test func playbackStillDrawsTheFrameItLandsOnAfterScrubbing() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        try await writeSolidVideo(to: base, color: .green, size: canvas, seconds: 4)
        let stroke = (0...20).map { CGPoint(x: 40 + CGFloat($0) * 28, y: 180 + 40 * sin(CGFloat($0) / 3)) }
        let marker = Annotation(kind: .marker(stroke), color: RGBA(1, 1, 0), lineWidth: 24)
        let project = Project(source: base, duration: 4, canvasSize: canvas, hasAudio: false).adding(annotation: marker, at: 0, duration: 4).project
        let built = try await CompositionBuilder.build(project)
        let item = await AVPlayerItem(asset: built.asset)
        await MainActor.run { item.videoComposition = built.videoComposition }
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        let player = await AVPlayer(playerItem: item)
        let compositor = await MainActor.run { item.customVideoCompositor as? ProjectCompositor }
        compositor?.requests.start()
        for step in 0..<30 {
            await player.seek(to: CMTime(seconds: Double(step % 15) * 0.25, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: { _ in })
            try await Task.sleep(for: .milliseconds(16))
        }
        let target = CMTime(seconds: 2, preferredTimescale: 600)
        #expect(await player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero))
        var shown = CMTime.invalid
        var seen: [Double] = []
        func landed() -> Bool {
            guard output.copyPixelBuffer(forItemTime: target, itemTimeForDisplay: &shown) != nil else {
                return false
            }
            seen.append(shown.seconds)
            return shown == target
        }
        let frameDeadline = ContinuousClock.now + landedFrameTimeout
        var arrived = landed()
        while !arrived, ContinuousClock.now < frameDeadline {
            try await Task.sleep(for: landedFramePollInterval)
            arrived = landed()
        }
        let requests = compositor.map { "\($0.requests.events)" } ?? "unknown, since the item had no ProjectCompositor"
        #expect(
            arrived,
            "The frame for 2 s never arrived in \(landedFrameTimeout); buffers seen were for \(seen) s; item at \(item.currentTime().seconds) s, status \(item.status.rawValue); new buffer for 2 s: \(output.hasNewPixelBuffer(forItemTime: target)); compositor since the scrub began: \(requests)"
        )
        let events = compositor?.requests.events ?? []
        #expect(endedAfterTheirCancel(events).isEmpty, "Requests ended after the cancel that should have ended them: \(events)")
    }

    @MainActor @Test func aSeekAfterPausingDrawsItsFrameInACutRecordingThatHeldStill() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        let size = CGSize(width: 320, height: 240), length = 43.0, target = 23.0
        try await writeSyntheticVideo(
            to: base, seconds: Int(length), fps: 60, width: 320, height: 240,
            bursts: [0..<0.45, 10.66..<11.9, 17.86..<19.1, 22.96..<23.2, 33.2..<34.2, 37.1..<42.5]
        )
        func clip(from start: Double, to end: Double, at time: Double, speed: Double = 1) -> Clip {
            var clip = Clip(source: base, sourceDuration: length, sourceStart: start, sourceEnd: end, start: time, size: size)
            clip.speed = speed
            return clip
        }
        var project = Project(source: base, duration: length, canvasSize: size, hasAudio: false)
        project.tracks[0].clips = [
            clip(from: 1.982, to: 17.072, at: 0), clip(from: 20.072, to: 25.047, at: 15.09), clip(from: 25.047, to: 35.047, at: 20.065, speed: 2), clip(from: 35.047, to: length, at: 25.065),
        ]
        let edited = project
        func draws(afterPausingAt pause: Double) async throws -> Bool {
            let built = try await CompositionBuilder.build(edited)
            let item = AVPlayerItem(asset: built.asset)
            item.videoComposition = built.videoComposition
            item.add(AVPlayerItemVideoOutput(pixelBufferAttributes: nil))
            let player = AVPlayer(playerItem: item)
            let seeker = PlayerSeeker(player)
            await player.seek(to: CMTime(seconds: pause - 1.2, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            player.play()
            let playDeadline = ContinuousClock.now + .seconds(10)
            while player.currentTime().seconds < pause, ContinuousClock.now < playDeadline {
                try await Task.sleep(for: .milliseconds(10))
            }
            player.pause()
            try await Task.sleep(for: .milliseconds(300))
            let requests = try #require(item.customVideoCompositor as? ProjectCompositor).requests
            requests.start()
            seeker.seek(to: CMTime(seconds: target, preferredTimescale: 600))
            let frameDeadline = ContinuousClock.now + landedFrameTimeout
            while !requests.events.contains(.finished(target)), ContinuousClock.now < frameDeadline {
                try await Task.sleep(for: landedFramePollInterval)
            }
            return requests.events.contains(.finished(target))
        }
        let pauses = [11.0, 11, 11, 11]
        let trials = pauses.map { pause in Task { @MainActor in try await draws(afterPausingAt: pause) } }
        for (pause, trial) in zip(pauses, trials) {
            #expect(try await trial.value, "paused at \(pause) s, and the frame for \(target) s was never drawn")
        }
    }
}

@Test func exportStaysH264UnlessH264WouldDropFrames() {
    #expect(!ProjectExporter.usesHEVC(canvas: CGSize(width: 1920, height: 1080), frameRate: 60))
    #expect(!ProjectExporter.usesHEVC(canvas: CGSize(width: 2560, height: 1600), frameRate: 60))
    #expect(!ProjectExporter.usesHEVC(canvas: CGSize(width: 3024, height: 1964), frameRate: 30))
    #expect(ProjectExporter.usesHEVC(canvas: CGSize(width: 2880, height: 1800), frameRate: 60))
    #expect(ProjectExporter.usesHEVC(canvas: CGSize(width: 3024, height: 1964), frameRate: 48))
    #expect(ProjectExporter.usesHEVC(canvas: CGSize(width: 1920, height: 1080), frameRate: 120))
}

@Test(arguments: [
    (CGSize(width: 5120, height: 2880), VideoCodec.h264, CGSize(width: 3840, height: 2160)),
    (CGSize(width: 3000, height: 5000), .h264, CGSize(width: 2304, height: 3840)),
    (CGSize(width: 3456, height: 2234), .h264, CGSize(width: 3456, height: 2234)),
    (CGSize(width: 6016, height: 3384), .hevc, CGSize(width: 6016, height: 3384)),
])
func anH264ExportFitsWhatOtherDevicesPlay(canvas: CGSize, codec: VideoCodec, encoded: CGSize) {
    #expect(AVVideoWriter.encodedSize(canvas: canvas, codec: codec) == encoded)
}
