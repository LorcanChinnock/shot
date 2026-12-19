import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mp4")
private let canvas = CGSize(width: 1000, height: 600)

private func project(duration: Double = 60) -> Project {
    Project(source: recording, duration: duration, canvasSize: canvas, hasAudio: false)
}

private func click(_ time: Double, _ x: Double = 0.5, _ y: Double = 0.5) -> RecordedClick {
    RecordedClick(time: time, x: x, y: y)
}

private func zoomed(_ clip: Clip, with keys: ClickZoom.Keys) -> Clip {
    var result = clip
    result.animation.position = keys.position
    result.animation.scale = keys.scale
    return result
}

private func frame(of clip: Clip, at time: Double) -> CGRect {
    var placed = clip
    placed.transform = clip.transform(atTimeline: clip.start + time)
    return LayerGeometry.frame(of: placed, canvas: canvas)
}

private func assertCovers(_ clip: Clip, visible: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
    for step in 0...Int(clip.length * 20) {
        let shown = frame(of: clip, at: Double(step) / 20)
        #expect(shown.minX <= visible.minX + 1e-6 && shown.minY <= visible.minY + 1e-6 && shown.maxX >= visible.maxX - 1e-6 && shown.maxY >= visible.maxY - 1e-6, "frame \(shown) at \(Double(step) / 20)", sourceLocation: sourceLocation)
    }
}

private func easedTimes(around click: Double) -> [Double] {
    [click - ClickZoom.leadIn, click, click + ClickZoom.hold, click + ClickZoom.hold + ClickZoom.easeOut]
}

private func nearly(_ times: [Double], _ expected: [Double]) -> Bool {
    times.count == expected.count && zip(times, expected).allSatisfy { abs($0 - $1) < 1e-9 }
}

@Test func aPointMapsToFractionsFromTheTopLeft() throws {
    let page = CGRect(x: 100, y: 50, width: 400, height: 200)
    let found = try #require(RecordedClicks.position(of: CGPoint(x: 150, y: 225), inPage: page))
    #expect(abs(found.x - 0.125) < 1e-9)
    #expect(abs(found.y - 0.125) < 1e-9)
    let corner = try #require(RecordedClicks.position(of: CGPoint(x: 500, y: 50), inPage: page))
    #expect(corner.x == 1 && corner.y == 1)
}

@Test func aClickOutsideThePageIsNotKept() {
    let page = CGRect(x: 0, y: 0, width: 400, height: 200)
    #expect(RecordedClicks.position(of: CGPoint(x: -1, y: 10), inPage: page) == nil)
    #expect(RecordedClicks.position(of: CGPoint(x: 10, y: 201), inPage: page) == nil)
    #expect(RecordedClicks.position(of: CGPoint(x: 10, y: 10), inPage: .zero) == nil)
}

@Test func aWindowThatWasReshapedMapsThroughTheLetterbox() throws {
    let page = CGRect(x: 0, y: 0, width: 200, height: 200)
    let output = CGSize(width: 400, height: 200)
    let centre = try #require(RecordedClicks.position(of: CGPoint(x: 100, y: 100), inPage: page, outputSize: output))
    #expect(abs(centre.x - 0.5) < 1e-9 && abs(centre.y - 0.5) < 1e-9)
    let left = try #require(RecordedClicks.position(of: CGPoint(x: 0, y: 100), inPage: page, outputSize: output))
    #expect(abs(left.x - 0.25) < 1e-9)
}

@Test func theClicksFileIsHiddenAndRoundTrips() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let movie = folder.appendingPathComponent("Recording.mp4")
    #expect(RecordedClicks.read(for: movie) == nil)
    let saved = RecordedClicks(clicks: [click(1.5, 0.25, 0.75)])
    try saved.write(for: movie)
    #expect(RecordedClicks.sidecarURL(for: movie).lastPathComponent.hasPrefix("."))
    #expect(RecordedClicks.read(for: movie) == saved)
}

@Test func aFileFromAnotherVersionIsLeftAlone() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let movie = folder.appendingPathComponent("Recording.mp4")
    try Data(#"{"version":99,"clicks":[]}"#.utf8).write(to: RecordedClicks.sidecarURL(for: movie))
    #expect(RecordedClicks.read(for: movie) == nil)
}

@Test func oneClickEasesInHoldsAndEasesOut() throws {
    let clip = project().main.clips[0]
    let keys = ClickZoom.keys(for: [click(10)], in: clip, canvas: canvas, visible: CGRect(origin: .zero, size: canvas))
    #expect(nearly(keys.scale.map(\.time), easedTimes(around: 10)))
    #expect(keys.scale.map(\.value) == [1, ClickZoom.scale, ClickZoom.scale, 1])
    #expect(keys.position.map(\.time) == keys.scale.map(\.time))
    #expect(keys.position.first?.value == .zero && keys.position.last?.value == .zero)
    #expect(keys.scale.allSatisfy { $0.easing == .easeInOut })
}

@Test func theZoomCentresOnTheClickWhenThereIsRoom() {
    let clip = project().main.clips[0]
    let keys = ClickZoom.keys(for: [click(10, 0.4, 0.6)], in: clip, canvas: canvas, visible: CGRect(origin: .zero, size: canvas))
    let shown = frame(of: zoomed(clip, with: keys), at: 10)
    let point = CGPoint(x: shown.minX + 0.4 * shown.width, y: shown.minY + 0.6 * shown.height)
    #expect(abs(point.x - 500) < 1e-6 && abs(point.y - 300) < 1e-6)
}

@Test func theFrameNeverShowsOutsideTheVideo() {
    let clip = project().main.clips[0]
    let visible = CGRect(origin: .zero, size: canvas)
    let clicks = [click(5, 0, 0), click(6, 1, 0), click(7, 1, 1), click(8, 0, 1), click(20, 0.02, 0.98), click(58, 1, 1)]
    let keys = ClickZoom.keys(for: clicks, in: clip, canvas: canvas, visible: visible)
    #expect(!keys.isEmpty)
    assertCovers(zoomed(clip, with: keys), visible: visible)
}

@Test func aCroppedFrameStillCoversWhatIsShown() {
    var base = project()
    base.frameCrop = CGRect(x: 200, y: 100, width: 600, height: 300)
    let clip = base.main.clips[0]
    let keys = ClickZoom.keys(for: [click(5, 0.1, 0.1), click(30, 0.9, 0.9)], in: clip, canvas: canvas, visible: base.outputRect)
    assertCovers(zoomed(clip, with: keys), visible: base.outputRect)
}

@Test func aClipThatDoesNotFillTheCanvasStaysCentredAlongThatSide() {
    var base = Project(source: recording, duration: 30, canvasSize: CGSize(width: 1000, height: 1000), hasAudio: false)
    base.tracks[0].clips[0].size = CGSize(width: 1000, height: 400)
    let clip = base.main.clips[0]
    let keys = ClickZoom.keys(for: [click(5, 0.5, 0.1)], in: clip, canvas: base.canvasSize, visible: base.outputRect)
    #expect(keys.position.allSatisfy { abs($0.value.height) < 1e-6 })
}

@Test func clicksCloseInTimeMakeOneZoomThatMoves() {
    let clip = project().main.clips[0]
    let visible = CGRect(origin: .zero, size: canvas)
    let keys = ClickZoom.keys(for: [click(10, 0.3, 0.5), click(12, 0.7, 0.5)], in: clip, canvas: canvas, visible: visible)
    #expect(keys.scale.filter { $0.value == 1 }.count == 2)
    let early = keys.position.last { $0.time <= 10 + 1e-6 }?.value.width ?? 0
    let late = keys.position.last { $0.time <= 12 + 1e-6 }?.value.width ?? 0
    #expect(early > late)
}

@Test func clicksFarApartMakeSeparateZooms() {
    let clip = project().main.clips[0]
    let keys = ClickZoom.keys(for: [click(10), click(20)], in: clip, canvas: canvas, visible: CGRect(origin: .zero, size: canvas))
    #expect(keys.scale.filter { $0.value == 1 }.count == 4)
    #expect(Keyframes.value(keys.scale, at: 15, base: 1) == 1)
    #expect(Keyframes.value(keys.scale, at: 20, base: 1) == ClickZoom.scale)
}

@Test func keyTimesStayInsideTheClipAndNeverRepeat() {
    let clip = project(duration: 12).main.clips[0]
    let keys = ClickZoom.keys(for: [click(0.05), click(0.1), click(11.9), click(11.95)], in: clip, canvas: canvas, visible: CGRect(origin: .zero, size: canvas))
    let times = keys.scale.map(\.time)
    #expect(times.allSatisfy { $0 >= 0 && $0 <= clip.length })
    #expect(zip(times, times.dropFirst()).allSatisfy { $1 - $0 > Keyframes.tolerance })
    assertCovers(zoomed(clip, with: keys), visible: CGRect(origin: .zero, size: canvas))
}

@Test func noClicksGiveNoKeyframes() {
    let clip = project().main.clips[0]
    #expect(ClickZoom.keys(for: [], in: clip, canvas: canvas, visible: CGRect(origin: .zero, size: canvas)).isEmpty)
}

@Test func theZoomStartsAndEndsOnTheClipsOwnPlacement() {
    var base = project()
    base.tracks[0].clips[0].transform = ClipTransform(offset: CGSize(width: 10, height: -5), scale: 1.2)
    let clip = base.main.clips[0]
    let keys = ClickZoom.keys(for: [click(10)], in: clip, canvas: canvas, visible: base.outputRect)
    #expect(keys.scale.first?.value == 1.2 && keys.scale.last?.value == 1.2)
    #expect(keys.scale.map(\.value).max().map { abs($0 - 1.2 * ClickZoom.scale) < 1e-9 } == true)
    #expect(keys.position.first?.value == CGSize(width: 10, height: -5))
}

@Test func aTurnedClipIsLeftAlone() {
    var base = project()
    base.tracks[0].clips[0].transform.rotation = 0.3
    #expect(ClickZoom.keys(for: [click(10)], in: base.main.clips[0], canvas: canvas, visible: base.outputRect).isEmpty)
}

@Test func clicksAreMeasuredFromWhereTheClipStartsInTheRecording() throws {
    var base = project()
    base.tracks[0].clips[0].sourceStart = 5
    base.tracks[0].clips[0].sourceEnd = 30
    let placements = base.clickPlacements(of: [click(2), click(10), click(31)], source: recording)
    #expect(placements.map(\.click.time) == [5])
    let zoomedProject = try #require(base.zoomingOnClicks([click(2), click(10), click(31)], source: recording))
    #expect(nearly(zoomedProject.main.clips[0].animation.scale.map(\.time), easedTimes(around: 5)))
}

@Test func aSplitRecordingGetsItsOwnZoomForEachPiece() throws {
    let base = try #require(project().splitting(at: 20))
    let changed = try #require(base.zoomingOnClicks([click(10), click(40)], source: recording))
    #expect(changed.main.clips.count == 2)
    #expect(changed.main.clips.allSatisfy { !$0.animation.scale.isEmpty })
    let firstKey = try #require(changed.main.clips[1].animation.scale.map(\.time).first)
    #expect(abs(firstKey - (40 - 20 - ClickZoom.leadIn)) < 1e-9)
}

@Test func cutsMoveTheClicksThatAreKept() throws {
    let cut = try #require(project().deleting(range: 10..<20))
    let kept = cut.clicksKept([click(5), click(15), click(25)], source: recording)
    #expect(kept.map(\.time) == [5, 15])
}

@Test func theStateSaysWhyTheZoomCannotBeAdded() throws {
    let base = project()
    #expect(base.clickZoomState(clicks: nil, source: recording) == .noData)
    #expect(base.clickZoomState(clicks: RecordedClicks(clicks: []), source: recording) == .noClicks)
    let clicks = RecordedClicks(clicks: [click(10)])
    #expect(base.clickZoomState(clicks: clicks, source: recording) == .ready)
    let changed = try #require(base.zoomingOnClicks(clicks.clicks, source: recording))
    #expect(changed.clickZoomState(clicks: clicks, source: recording) == .alreadyZoomed)
    #expect(changed.zoomingOnClicks([], source: recording) == nil)
}

@Test func aTurnedVideoSaysSoRatherThanOfferingAZoomThatDoesNothing() throws {
    var turned = project()
    turned.tracks[0].clips[0].transform.rotation = 0.3
    let clicks = RecordedClicks(clicks: [click(10)])
    #expect(turned.clickZoomState(clicks: clicks, source: recording) == .turned)
    #expect(turned.zoomingOnClicks(clicks.clicks, source: recording) == nil)
}

@Test func renamingClearsALeftoverClicksFileAtTheNewName() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let old = folder.appendingPathComponent("A.mp4")
    let renamed = folder.appendingPathComponent("B.mp4")
    try RecordedClicks(clicks: [click(1)]).write(for: renamed)
    RecordedClicks.move(from: old, to: renamed)
    #expect(RecordedClicks.read(for: renamed) == nil)
    try RecordedClicks(clicks: [click(2)]).write(for: renamed)
    try RecordedClicks(clicks: [click(3)]).write(for: old)
    RecordedClicks.move(from: old, to: renamed)
    #expect(RecordedClicks.read(for: renamed)?.clicks.map(\.time) == [3])
    #expect(RecordedClicks.read(for: old) == nil)
}

@Test func clicksFollowTheSpeedOfTheirSection() throws {
    let doubled = try #require(project(duration: 20).setting(speed: 2, over: 0 ..< 20)).project
    let clip = try #require(doubled.main.clips.first)
    #expect(doubled.clickPlacements(of: [click(4), click(12)], source: recording).map(\.click.time) == [2, 6])
    #expect(doubled.clicksKept([click(4), click(12)], source: recording).map(\.time) == [clip.start + 2, clip.start + 6])
    let zoomed = try #require(doubled.zoomingOnClicks([click(12)], source: recording))
    let times = try #require(zoomed.main.clips.first?.animation.scale.map(\.time))
    #expect(times.contains { abs($0 - 6) < 0.01 })
}

@Test func clicksTrimmedAwayCountAsNoClicks() throws {
    let trimmed = try #require(project().deleting(range: 0..<30))
    #expect(trimmed.clickZoomState(clicks: RecordedClicks(clicks: [click(10)]), source: recording) == .noClicks)
}
