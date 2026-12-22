import AVFoundation
import CoreImage
import ImageIO
import Testing
@testable import ShotCore

private let canvas = CGSize(width: 640, height: 360)
private let gray = Color(r: 128, g: 128, b: 128)

private func temp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(name)")
}

private func box(at rect: CGRect = CGRect(x: 220, y: 130, width: 200, height: 100)) -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: rect), color: RGBA(1, 0, 0), fill: RGBA(1, 0, 0), lineWidth: 2)
}

private func project(with annotation: Annotation, lasting seconds: Double = 4) -> (project: Project, clip: UUID) {
    Project(source: URL(fileURLWithPath: "/nowhere/base.mp4"), duration: seconds, canvasSize: canvas, hasAudio: false)
        .adding(annotation: annotation, at: 0, duration: seconds)
}

private func clip(_ entrance: EdgeAnimation?, _ exit: EdgeAnimation? = nil, lasting seconds: Double = 4) -> AnnotationClip {
    var result = AnnotationClip(annotation: box(), start: 0, duration: seconds)
    result.entrance = entrance
    result.exit = exit
    return result
}

@Test func nothingAnimatesUnlessAnAnimationIsSet() {
    let plain = clip(nil)
    for time in [0.0, 0.01, 2, 3.99] {
        #expect(plain.edgeState(atTimeline: time, canvas: canvas) == .rest)
    }
    #expect(!plain.animatesAtItsEnds)
}

@Test(arguments: EdgeAnimation.Preset.allCases)
func everyPresetStartsAwayFromRestAndLandsOnIt(preset: EdgeAnimation.Preset) {
    let animated = clip(EdgeAnimation(preset: preset), EdgeAnimation(preset: preset))
    #expect(animated.edgeState(atTimeline: 0, canvas: canvas) != .rest)
    #expect(animated.edgeState(atTimeline: 0.5, canvas: canvas) == .rest)
    #expect(animated.edgeState(atTimeline: 2, canvas: canvas) == .rest)
    #expect(animated.edgeState(atTimeline: 3.99, canvas: canvas) != .rest)
}

@Test func popBouncesInAndShrinksAwayOverItsWholeLength() {
    let pop = EdgeAnimation(preset: .pop, length: 1)
    let animated = clip(pop, pop)
    let arriving = stride(from: 0.0, to: 1.0, by: 0.05).map { animated.edgeState(atTimeline: $0, canvas: canvas).scale }
    #expect(arriving.contains { $0 > 1 }, "the bounce")
    let leaving = stride(from: 3.0, through: 4.0, by: 0.1).map { animated.edgeState(atTimeline: $0, canvas: canvas) }
    #expect(zip(leaving, leaving.dropFirst()).allSatisfy { $1.scale < $0.scale && $1.opacity < $0.opacity })
    #expect(leaving[5].scale < 0.85 && leaving[5].opacity < 0.8, "well on its way halfway through")
}

@Test(arguments: [
    (EdgeAnimation.Side.left, CGSize(width: -224, height: 0)), (.right, CGSize(width: 224, height: 0)),
    (.top, CGSize(width: 0, height: -126)), (.bottom, CGSize(width: 0, height: 126)),
])
func aSlideStartsOffToItsSideAndLeavesTowardsIt(side: EdgeAnimation.Side, away: CGSize) {
    let slide = EdgeAnimation(preset: .slide, side: side)
    let animated = clip(slide, slide)
    for time in [0.0, 4] {
        let offset = animated.edgeState(atTimeline: time, canvas: canvas).offset
        #expect(abs(offset.width - away.width) < 1e-6 && abs(offset.height - away.height) < 1e-6, "got \(offset)")
    }
}

@Test func animationsLongerThanTheClipShrinkTogetherAndKeepTheirStoredLengths() {
    let short = clip(EdgeAnimation(preset: .fade, length: 2), EdgeAnimation(preset: .fade, length: 1), lasting: 1.5)
    #expect(short.shownEdgeLengths.entrance == 1)
    #expect(short.shownEdgeLengths.exit == 0.5)
    #expect(short.entrance?.length == 2)
}

@Test func keyframedValuesAreKeptUnderAnAnimation() {
    var animated = clip(EdgeAnimation(preset: .fade, length: 1))
    animated.transform.opacity = 0.5
    #expect(animated.rendered(atTimeline: 2).opacity == 0.5)
    #expect(abs(animated.rendered(atTimeline: 0.5).opacity - 0.375) < 1e-9)
}

@Test func settingALengthStopsWhereTheOtherAnimationStarts() throws {
    let (base, id) = project(with: box(), lasting: 2)
    let started = try #require(base.setting(EdgeAnimation(preset: .fade, length: 1.5), on: .entrance, ofClip: id))
    let both = try #require(started.setting(EdgeAnimation(preset: .pop, length: 2), on: .exit, ofClip: id))
    #expect(both.edgeAnimation(.exit, ofClip: id)?.length == 0.5)
    let cleared = try #require(both.setting(nil, on: .entrance, ofClip: id))
    #expect(cleared.edgeAnimation(.entrance, ofClip: id) == nil)
    #expect(cleared.edgeAnimation(.exit, ofClip: id)?.preset == .pop)
}

@Test func onlyStrokesCanBeDrawnOn() {
    let (boxed, boxID) = project(with: box())
    #expect(!boxed.edgePresets(forClip: boxID).contains(.drawOn))
    #expect(boxed.setting(EdgeAnimation(preset: .drawOn), on: .entrance, ofClip: boxID) == nil)
    let (lined, lineID) = project(with: Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 100, y: 100)), color: RGBA(1, 0, 0), lineWidth: 4))
    #expect(lined.edgePresets(forClip: lineID) == EdgeAnimation.Preset.allCases)
}

@Test func aPreviewPlaysTheAnimationAndComesToRestWhereTheObjectIsFullyThere() throws {
    let (base, id) = project(with: box(), lasting: 4)
    #expect(base.edgePreview(.entrance, ofClip: id) == nil)
    let animated = try #require(base.setting(EdgeAnimation(preset: .fade, length: 1), on: .entrance, ofClip: id)?.setting(EdgeAnimation(preset: .fade), on: .exit, ofClip: id))
    let entrance = try #require(animated.edgePreview(.entrance, ofClip: id))
    #expect(abs(entrance.plays.lowerBound) < 1e-9 && abs(entrance.plays.upperBound - 1) < 1e-9 && abs(entrance.rest - 1) < 1e-9)
    let exit = try #require(animated.edgePreview(.exit, ofClip: id))
    #expect(abs(exit.plays.lowerBound - 3.2) < 1e-9 && abs(exit.plays.upperBound - 4) < 1e-9 && abs(exit.rest - 3.5) < 1e-9)
}

@Test func theTimelineShowsAWedgeForEachAnimatedEnd() throws {
    let (base, id) = project(with: box(), lasting: 4)
    #expect(base.edgeWedges(ofClip: id, pointsPerSecond: 100).isEmpty)
    let animated = try #require(base.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: id)?.setting(EdgeAnimation(preset: .fade, length: 1), on: .exit, ofClip: id))
    let wedges = animated.edgeWedges(ofClip: id, pointsPerSecond: 100)
    #expect(wedges == [
        EdgeWedge(edge: .entrance, length: 0.5, outerX: 0, handleX: 50),
        EdgeWedge(edge: .exit, length: 1, outerX: 400, handleX: 300),
    ])
    #expect(EdgeWedge.grabbed(among: wedges, at: 55, belowTop: 2) == .entrance)
    #expect(EdgeWedge.grabbed(among: wedges, at: 295, belowTop: -6) == .exit)
    #expect(EdgeWedge.grabbed(among: wedges, at: 55, belowTop: 18) == nil, "the keyframes and the clip below stay grabbable")
    #expect(EdgeWedge.grabbed(among: wedges, at: 150, belowTop: 2) == nil)
}

@Test func handlesThatMeetAreToldApartByTheSideYouPressOn() {
    let met = [EdgeWedge(edge: .entrance, length: 1, outerX: 0, handleX: 100), EdgeWedge(edge: .exit, length: 1, outerX: 200, handleX: 100)]
    #expect(EdgeWedge.grabbed(among: met, at: 97, belowTop: 0) == .entrance)
    #expect(EdgeWedge.grabbed(among: met, at: 103, belowTop: 0) == .exit)
}

@Test func draggingAHandleSetsTheLengthInFramesAndStopsAtTheOtherOne() throws {
    let (base, id) = project(with: box(), lasting: 2)
    let animated = try #require(base.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: id)?.setting(EdgeAnimation(preset: .fade), on: .exit, ofClip: id))
    func length(_ edge: AnimationEdge, at time: Double) -> Double? {
        animated.draggingEdge(edge, ofClip: id, toTimeline: time)?.edgeAnimation(edge, ofClip: id)?.length
    }
    #expect(abs((length(.entrance, at: 0.71) ?? 0) - 21.0 / 30) < 1e-9)
    #expect(length(.entrance, at: 1.9) == 1.5)
    #expect(length(.entrance, at: -1) == EdgeAnimation.lengths.lowerBound)
    #expect(abs((length(.exit, at: 1) ?? 0) - 1) < 1e-9)
}

@Test(arguments: [
    Annotation.Kind.pixelate(CGRect(x: 220, y: 130, width: 200, height: 100)), .blur(CGRect(x: 220, y: 130, width: 200, height: 100)),
])
func aRedactionNeverAnimatesEvenIfOneWasSaved(kind: Annotation.Kind) throws {
    let redaction = Annotation(kind: kind, color: RGBA(0, 0, 0), lineWidth: 2)
    let (base, id) = project(with: redaction)
    #expect(base.edgePresets(forClip: id).isEmpty)
    #expect(base.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: id) == nil)

    var stored = try #require(base.annotationClip(id))
    for preset in EdgeAnimation.Preset.allCases {
        stored.entrance = EdgeAnimation(preset: preset)
        stored.exit = EdgeAnimation(preset: preset)
        for time in [0.0, 0.1, 2, 3.9, 3.999] {
            let drawn = stored.rendered(atTimeline: time, canvas: canvas)
            #expect(drawn.opacity == 1 && drawn.wipe == nil && drawn.annotation == redaction)
        }
    }
    let saved = base.changingAnnotations([id]) { $0 = stored }
    #expect(saved.edgeWedges(ofClip: id, pointsPerSecond: 100).isEmpty)
    #expect(saved.edgePreview(.entrance, ofClip: id) == nil)
    #expect(saved.isAtDefaults(clip: id))
}

@Test func splittingKeepsTheInOnTheFirstPieceAndTheOutOnTheLast() throws {
    let (base, id) = project(with: box())
    let animated = try #require(base.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: id)?.setting(EdgeAnimation(preset: .pop), on: .exit, ofClip: id))
    let split = try #require(animated.splitting(at: 2))
    let pieces = split.annotationClips.sorted { $0.start < $1.start }
    #expect(pieces.map { $0.entrance?.preset } == [.fade, nil])
    #expect(pieces.map { $0.exit?.preset } == [nil, .pop])
}

@Test func cuttingTheStartOfAClipKeepsItsAnimations() throws {
    var base = Project(source: URL(fileURLWithPath: "/nowhere/base.mp4"), duration: 6, canvasSize: canvas, hasAudio: false)
    base.tracks[0].clips[0].entrance = EdgeAnimation(preset: .fade)
    base.tracks[0].clips[0].exit = EdgeAnimation(preset: .zoom)
    let headless = try #require(base.removing(gaps: [0..<1]))
    #expect(headless.main.clips.map { $0.entrance?.preset } == [.fade])
    #expect(headless.main.clips.map { $0.exit?.preset } == [.zoom])
    let holed = try #require(base.removing(gaps: [2..<3]))
    #expect(holed.main.clips.map { $0.entrance?.preset } == [.fade, nil])
    #expect(holed.main.clips.map { $0.exit?.preset } == [nil, .zoom])
}

@Test func anAnimationTakesAnExportOffTheTrimOnlyPathAndResetClearsIt() throws {
    var base = Project(source: URL(fileURLWithPath: "/nowhere/base.mp4"), duration: 4, canvasSize: canvas, hasAudio: false)
    let id = base.main.clips[0].id
    #expect(base.trimEdit != nil)
    base = try #require(base.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: id))
    #expect(base.trimEdit == nil)
    #expect(!base.isAtDefaults(clip: id))
    #expect(try #require(base.resetting(clip: id)).isAtDefaults(clip: id))
}

@Test func projectsSavedBeforeAnimationsOpenWithoutThemAndSavedOnesComeBack() throws {
    let (base, id) = project(with: box())
    let saved = try JSONEncoder().encode(base)
    #expect(!String(decoding: saved, as: UTF8.self).contains("entrance"), "a project without animations stores no animation keys")
    let old = try JSONDecoder().decode(Project.self, from: saved)
    #expect(old.annotationClip(id)?.animatesAtItsEnds == false)
    let animated = try #require(base.setting(EdgeAnimation(preset: .wipe, side: .top), on: .entrance, ofClip: id))
    let reopened = try JSONDecoder().decode(Project.self, from: JSONEncoder().encode(animated))
    #expect(reopened.annotationClip(id)?.entrance == EdgeAnimation(preset: .wipe, side: .top))
}

private struct Probe {
    var time: Double
    var x: Double
    var y: Double
}

private func color(of image: CGImage, x: Double, y: Double) -> Color {
    var bytes = [UInt8](repeating: 0, count: 4)
    let context = CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: -x * Double(image.width), y: -(1 - y) * Double(image.height), width: Double(image.width), height: Double(image.height)))
    return Color(r: bytes[0], g: bytes[1], b: bytes[2])
}

private func previewColors(of project: Project, at probes: [Probe]) async throws -> [Color] {
    let built = try await CompositionBuilder.build(project)
    let generator = AVAssetImageGenerator(asset: built.asset)
    generator.videoComposition = built.videoComposition
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    var colors: [Color] = []
    for probe in probes {
        let image = try await generator.image(at: CMTime(seconds: probe.time, preferredTimescale: 600)).image
        colors.append(color(of: image, x: probe.x, y: probe.y))
    }
    return colors
}

private func gifColors(of project: Project, at probes: [Probe]) async throws -> [Color] {
    let output = temp("out.gif")
    defer { try? FileManager.default.removeItem(at: output) }
    try await VideoExportPlan.compositeGIF(project, fps: 10, maxWidth: canvas.width, speed: 1).run(to: output)
    let source = try #require(CGImageSourceCreateWithURL(output as CFURL, nil))
    return try probes.map { probe in
        let image = try #require(CGImageSourceCreateImageAtIndex(source, Int((probe.time * 10).rounded()), nil))
        return color(of: image, x: probe.x, y: probe.y)
    }
}

extension CompositingMediaTests {
    @Test(arguments: [EdgeAnimation.Preset.fade, .pop, .slide, .zoom, .wipe])
    func anAnimatedAnnotationLooksTheSameInPreviewMP4AndGIF(preset: EdgeAnimation.Preset) async throws {
        let base = temp("base.mp4"), output = temp("out.mp4")
        defer { [base, output].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: gray, size: canvas, seconds: 3)
        let (added, id) = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: box(), at: 0, duration: 3)
        let animation = EdgeAnimation(preset: preset, length: 1)
        let animated = try #require(added.setting(animation, on: .entrance, ofClip: id)?.setting(animation, on: .exit, ofClip: id))
        let probes = [0.0, 0.5, 1.5, 2.5].flatMap { time in [0.36, 0.64].map { Probe(time: time, x: $0, y: 0.5) } }

        let preview = try await previewColors(of: animated, at: probes)
        try await ProjectExporter.export(animated, to: output)
        var mp4: [Color] = []
        for probe in probes {
            mp4.append(try await pixel(in: output, at: probe.time, x: probe.x, y: probe.y))
        }
        let gif = try await gifColors(of: animated, at: probes)

        for (index, probe) in probes.enumerated() {
            #expect(preview[index].isNear(mp4[index], tolerance: 40), "MP4 at \(probe.time) s, x \(probe.x): \(preview[index]) and \(mp4[index])")
            #expect(preview[index].isNear(gif[index], tolerance: 40), "GIF at \(probe.time) s, x \(probe.x): \(preview[index]) and \(gif[index])")
        }
        #expect(preview[4].isNear(.red, tolerance: 60), "at rest in the middle, got \(preview[4])")
        #expect(!preview[0].isNear(.red, tolerance: 60), "not there on the first frame, got \(preview[0])")
    }

    @Test func aWipeUncoversAnAnnotationFromItsSide() async throws {
        let base = temp("base.mp4")
        defer { try? FileManager.default.removeItem(at: base) }
        try await writeSolidVideo(to: base, color: gray, size: canvas, seconds: 3)
        let (added, id) = Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false).adding(annotation: box(), at: 0, duration: 3)
        for (side, covered) in [(EdgeAnimation.Side.left, 0.64), (.right, 0.36)] {
            let animated = try #require(added.setting(EdgeAnimation(preset: .wipe, length: 1, side: side), on: .entrance, ofClip: id))
            let shown = try await previewColors(of: animated, at: [Probe(time: 0.5, x: 1 - covered, y: 0.5), Probe(time: 0.5, x: covered, y: 0.5)])
            #expect(shown[0].isNear(.red, tolerance: 60), "\(side): \(shown[0])")
            #expect(shown[1].isNear(gray, tolerance: 40), "\(side): \(shown[1])")
        }
    }

    @Test(arguments: [true, false])
    func anAnimatedVideoClipWipesAndFades(styled: Bool) async throws {
        let base = temp("base.mp4"), top = temp("top.mp4")
        defer { [base, top].forEach { try? FileManager.default.removeItem(at: $0) } }
        try await writeSolidVideo(to: base, color: .red, size: canvas, seconds: 3)
        try await writeSolidVideo(to: top, color: .blue, size: canvas, seconds: 3)
        let (imported, id) = try #require(Project(source: base, duration: 3, canvasSize: canvas, hasAudio: false)
            .importing(ImportedMedia(source: top, duration: 3, size: canvas, hasAudio: false), at: 0))
        var placed = try #require(imported.setting(transform: ClipTransform(scale: 0.5), of: id))
        if styled {
            for track in placed.tracks.indices {
                for index in placed.tracks[track].clips.indices where placed.tracks[track].clips[index].id == id {
                    placed.tracks[track].clips[index].cornerRadius = 8
                }
            }
        }
        let animated = try #require(placed.setting(EdgeAnimation(preset: .wipe, length: 1), on: .entrance, ofClip: id)?
            .setting(EdgeAnimation(preset: .fade, length: 1), on: .exit, ofClip: id))
        let shown = try await previewColors(of: animated, at: [
            Probe(time: 0.5, x: 0.3, y: 0.5), Probe(time: 0.5, x: 0.7, y: 0.5), Probe(time: 1.5, x: 0.7, y: 0.5), Probe(time: 2.9, x: 0.5, y: 0.5),
        ])
        #expect(shown[0].isNear(.blue, tolerance: 60), "uncovered half: \(shown[0])")
        #expect(shown[1].isNear(.red, tolerance: 60), "covered half: \(shown[1])")
        #expect(shown[2].isNear(.blue, tolerance: 60), "at rest: \(shown[2])")
        #expect(shown[3].isNear(.red, tolerance: 80), "faded out: \(shown[3])")
    }
}
