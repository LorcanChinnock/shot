import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")
private let voice = URL(fileURLWithPath: "/tmp/voice.m4a")
private let newVoice = URL(fileURLWithPath: "/tmp/voice-2.m4a")

private func project(duration: Double = 10) -> Project {
    Project(source: recording, duration: duration, canvasSize: CGSize(width: 640, height: 360), hasAudio: true)
}

private func rect() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 10, y: 10, width: 50, height: 30)), color: RGBA.presets[0], lineWidth: 4)
}

private func near(_ value: Double?, _ expected: Double) -> Bool {
    value.map { abs($0 - expected) < 0.02 } ?? false
}

private func lane(of id: UUID, in project: Project) -> Int? {
    project.tracks.firstIndex { $0.annotations.contains { $0.id == id } }
}

private func locking(_ id: UUID, in project: Project) throws -> Project {
    var result = project
    let index = try #require(lane(of: id, in: project))
    result.tracks[index].isLocked = true
    return result
}

@Test func deletingAVideoClipMovesWhatComesAfterItToo() throws {
    let split = try #require(project().splitting(at: 3)?.splitting(at: 5))
    let (annotated, note) = split.adding(annotation: rect(), at: 6, duration: 2)
    let middle = try #require(annotated.main.clips.first { near($0.start, 3) })
    let cut = try #require(annotated.deleting(clip: middle.id))
    #expect(near(cut.duration, 8))
    #expect(near(cut.annotationClip(note)?.start, 4))
}

@Test func aLockedLaneIsLeftAloneByACut() throws {
    let (annotated, note) = project().adding(annotation: rect(), at: 6, duration: 2)
    let locked = try locking(note, in: annotated)
    let cut = try #require(locked.removing(gaps: [3 ..< 5]))
    #expect(near(cut.main.clips.last?.end, 8))
    #expect(cut.annotationClip(note)?.start == 6)
    #expect(cut.tracks[1].clips.map(\.start) == [0, 3])
}

@Test func aLockedLaneIsLeftAloneByASpeedChange() throws {
    let (annotated, note) = project().adding(annotation: rect(), at: 6, duration: 2)
    let locked = try locking(note, in: annotated)
    let faster = try #require(locked.setting(speed: 2, over: 2 ..< 4)).project
    #expect(near(faster.main.clips.last?.end, 9))
    #expect(faster.annotationClip(note)?.start == 6)
    #expect(faster.annotationClip(note)?.duration == 2)
    #expect(faster.tracks[1].clips.contains { $0.speed == 2 })
}

@Test func aLaneTheCutEmptiesGoesButAnEmptyOneAlreadyThereStays() throws {
    let (annotated, inside) = project().adding(annotation: rect(), at: 3.2, duration: 1)
    var withSpare = annotated
    withSpare.tracks.append(Track(kind: .overlay))
    let cut = try #require(withSpare.removing(gaps: [3 ..< 5]))
    #expect(cut.annotationClip(inside) == nil)
    #expect(cut.tracks.count == withSpare.tracks.count - 1)
    #expect(cut.tracks.last?.id == withSpare.tracks.last?.id)
}

@Test func trimIdleCountsTheSpeedOfTheEndClips() throws {
    let doubled = try #require(project().setting(speed: 2, over: 0 ..< 10)).project
    let ends = doubled.idleEnds(firstClipKeeps: TrimRange(start: 4, end: 10, duration: 10), lastClipKeeps: TrimRange(start: 0, end: 8, duration: 10))
    #expect(near(ends.lead, 2))
    #expect(near(ends.trail, 1))
    let trimmed = try #require(doubled.trimmingIdle(ends))
    #expect(near(trimmed.duration, 2))
    #expect(near(trimmed.main.clips.first?.sourceStart, 4))
}

@Test func captionsLandWhereTheWordIsHeardOnASpedUpSection() throws {
    let doubled = try #require(project().setting(speed: 2, over: 0 ..< 10)).project
    let mapped = doubled.captionWords(from: [recording: [CaptionWord(text: "hello", start: 4, end: 5)]])
    #expect(near(mapped.first?.start, 2))
    #expect(near(mapped.first?.end, 2.5))
}

@Test func aNewTakeClearsTheRightPartOfASpedUpOne() throws {
    let spoken = try #require(project().addingVoiceover(source: voice, duration: 4, at: 0)).project
    let doubled = try #require(spoken.setting(speed: 2, over: 0 ..< 10)).project
    let retaken = try #require(doubled.addingVoiceover(source: newVoice, duration: 0.5, at: 1)).project
    let old = try #require(retaken.tracks.first { $0.isVoiceover }).clips.filter { $0.source == voice }.sorted { $0.start < $1.start }
    #expect(old.count == 2)
    #expect(near(old.first?.sourceEnd, 2))
    #expect(near(old.last?.sourceStart, 3))
    #expect(near(old.last?.start, 1.5))
}

@Test func draggingTheStartHandleMovesWhatYouAddedWithTheVideo() throws {
    let (annotated, note) = project().adding(annotation: rect(), at: 6, duration: 2)
    let trimmed = try #require(annotated.trimmingMain(.start, toSource: 2))
    #expect(near(trimmed.annotationClip(note)?.start, 4))
    let grown = try #require(trimmed.trimmingMain(.start, toSource: 1))
    #expect(near(grown.annotationClip(note)?.start, 5))
    #expect(near(grown.main.clips.first?.sourceStart, 1))
}

@Test func anImportedClipsPictureAndSoundStayTogetherWhenOnlyOneLaneIsLocked() throws {
    let media = ImportedMedia(source: URL(fileURLWithPath: "/tmp/added.mov"), duration: 5, size: CGSize(width: 320, height: 180), hasAudio: true)
    var (imported, picture) = try #require(project().importing(media, at: 5))
    let pictureLane = try #require(imported.tracks.firstIndex { $0.clips.contains { $0.id == picture } })
    imported.tracks[pictureLane].isLocked = true
    let cut = try #require(imported.removing(gaps: [6 ..< 7]))
    let lanes = cut.tracks.dropFirst(2).filter { $0.clips.contains { $0.source == media.source } }
    let added = lanes.flatMap(\.clips)
    let pictures = lanes.filter { $0.kind == .video }.flatMap(\.clips).map(\.start).sorted()
    let sounds = lanes.filter { $0.kind == .audio }.flatMap(\.clips).map(\.start).sorted()
    #expect(pictures.count == 2)
    #expect(pictures == sounds)
    #expect(near(added.map(\.end).max(), 9))
}
