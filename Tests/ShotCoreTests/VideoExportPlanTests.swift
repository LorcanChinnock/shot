import AVFoundation
import Foundation
import Testing
@testable import ShotCore

private let source = URL(fileURLWithPath: "/tmp/recording.mov")

private func recording(audio: Bool = true) -> Project {
    Project(source: source, duration: 10, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: audio)
}

private func drawn() -> Project {
    var project = recording()
    let audio = project.tracks.firstIndex { $0.kind == .audio }!
    project.tracks[audio].isMuted = true
    return project
}

@Test func aTrimExportsFromTheRecordingInTheChosenFormat() {
    let project = recording()
    #expect(project.trimEdit != nil)
    let mp4 = VideoExportPlan(project: project, options: VideoExportOptions(format: .mp4, muted: true, speed: 2))
    #expect(mp4 == .trimmed(source: source, range: TrimRange(duration: 10), cuts: CutList(), speed: 2, muted: true, fileType: .mp4))
    let gif = VideoExportPlan(project: project, options: VideoExportOptions(format: .gif, gifFrameRate: 10, gifWidth: VideoExportOptions.originalWidth, speed: 1.5))
    #expect(gif == .trimmedGIF(source: source, range: TrimRange(duration: 10), cuts: CutList(), fps: 10, maxWidth: nil, speed: 1.5))
}

@Test func anEditThatHasToBeDrawnExportsTheProject() {
    let project = drawn()
    #expect(project.trimEdit == nil)
    let mp4 = VideoExportPlan(project: project, options: VideoExportOptions(format: .mp4, speed: 2))
    #expect(mp4 == .composite(project, fileType: .mp4))
    let gif = VideoExportPlan(project: project, options: VideoExportOptions(format: .gif, gifFrameRate: 24, gifWidth: 480, speed: 2))
    #expect(gif == .compositeGIF(project, fps: 24, maxWidth: 480, speed: 2))
}

@Test func mutingADrawnExportMutesEverySoundTrack() {
    var project = drawn()
    project.tracks[0].isHidden = true
    guard case let .composite(exported, _) = VideoExportPlan(project: project, options: VideoExportOptions(format: .mp4, muted: true)) else {
        Issue.record("expected a drawn export")
        return
    }
    let soundTracks = exported.tracks.filter { $0.kind == .audio }
    #expect(!soundTracks.isEmpty && soundTracks.allSatisfy { $0.isMuted })
    #expect(exported.tracks[0].isHidden)
}

@Test func aCopyKeepsTheRecordingsSpeedSoundAndFormat() {
    #expect(VideoExportPlan.copy(of: recording(), as: .mov) == .trimmed(source: source, range: TrimRange(duration: 10), cuts: CutList(), speed: 1, muted: false, fileType: nil))
    let edited = drawn()
    #expect(VideoExportPlan.copy(of: edited, as: .mov) == .composite(edited, fileType: .mov))
}

@Test func aDrawnMP4IsEstimatedFromTheCanvasAndSound() async throws {
    let silent = drawn()
    #expect(ProjectExporter.estimatedSize(of: silent) > 0)
    #expect(try await VideoExportPlan.composite(silent, fileType: .mp4).estimate() == ProjectExporter.estimatedSize(of: silent))

    var sound = recording()
    sound.tracks[0].isHidden = true
    #expect(ProjectExporter.estimatedSize(of: sound) > ProjectExporter.estimatedSize(of: silent))

    var shorter = Project(source: source, duration: 5, canvasSize: CGSize(width: 1920, height: 1080), hasAudio: false)
    shorter.tracks[0].isHidden = true
    #expect(ProjectExporter.estimatedSize(of: shorter) < ProjectExporter.estimatedSize(of: silent))
}

private func edited(_ edit: String) throws -> Project {
    let plain = recording()
    let picture = plain.main.clips[0].id
    switch edit {
    case "keyframed picture":
        return try #require(plain.togglingKeyframe(.scale, ofClip: picture, at: 2))
    case "keyframed sound":
        return try #require(plain.togglingKeyframe(.volume, ofClip: plain.tracks[1].clips[0].id, at: 2))
    case "animated entrance":
        return try #require(plain.setting(EdgeAnimation(preset: .fade), on: .entrance, ofClip: picture))
    case "rounded corners":
        return try #require(plain.setting(cornerRadius: 20, of: picture))
    case "shadow":
        return try #require(plain.setting(style: ObjectStyle(shadow: ShadowPreset.float.shadow(scale: 1)), of: picture))
    case "sped up":
        return try #require(plain.setting(speed: 4, over: 2 ..< 6)).project
    case "annotated":
        let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 10, y: 10, width: 50, height: 30)), color: RGBA.presets[0], lineWidth: 4)
        return plain.adding(annotation: box, at: 2).project
    case "muted":
        return drawn()
    default:
        return plain
    }
}

@Test(arguments: ["keyframed picture", "keyframed sound", "animated entrance", "rounded corners", "shadow", "sped up", "annotated", "muted"])
func anEditThatChangesThePictureOrSoundIsDrawnRatherThanTrimmed(_ edit: String) throws {
    #expect(recording().trimEdit != nil)
    #expect(try edited(edit).trimEdit == nil)
}
