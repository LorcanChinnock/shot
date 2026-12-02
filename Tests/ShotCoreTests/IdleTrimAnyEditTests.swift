import Foundation
import Testing
@testable import ShotCore

private let recording = URL(fileURLWithPath: "/tmp/recording.mov")

private func project() -> Project {
    Project(source: recording, duration: 10, canvasSize: CGSize(width: 640, height: 360), hasAudio: true)
}

private func rect() -> Annotation {
    Annotation(kind: .shape(.rectangle, rect: CGRect(x: 10, y: 10, width: 50, height: 30)), color: RGBA.presets[0], lineWidth: 4)
}

private func keeps(_ start: Double, _ end: Double) -> TrimRange {
    TrimRange(start: start, end: end, duration: 10)
}

@Test func idleEndsAroundAnAnnotationMoveItWithTheVideo() throws {
    let (annotated, id) = project().adding(annotation: rect(), at: 3)
    let ends = annotated.idleEnds(firstClipKeeps: keeps(2, 8), lastClipKeeps: keeps(2, 8))
    #expect(ends == Project.IdleEnds(lead: 2, trail: 2))
    let trimmed = try #require(annotated.trimmingIdle(ends))
    #expect(abs(trimmed.duration - 6) < 1e-9)
    #expect(trimmed.annotationClip(id)?.start == 1)
    #expect(trimmed.main.clips.first?.sourceStart == 2)
    let sound = try #require(trimmed.tracks.first { $0.kind == .audio }?.clips.first)
    #expect(sound.start == 0, "the recording's own sound moves back once, with its video")
    #expect(sound.sourceStart == 2)
}

@Test func idleTrimStopsShortOfAnythingAddedOnOtherLanes() {
    let (annotated, _) = project().adding(annotation: rect(), at: 1)
    let ends = annotated.idleEnds(firstClipKeeps: keeps(3, 9.8), lastClipKeeps: keeps(3, 9.8))
    #expect(ends.lead == 1)
    #expect(ends.trail == 0, "a saving under the shortest worth making is skipped")
}

@Test func anAnnotationRunningToTheEndKeepsTheEnd() {
    let (annotated, _) = project().adding(annotation: rect(), at: 7)
    let ends = annotated.idleEnds(firstClipKeeps: keeps(0, 6), lastClipKeeps: keeps(0, 6))
    #expect(ends == Project.IdleEnds(lead: 0, trail: 0))
    #expect(annotated.trimmingIdle(ends) == nil)
}

@Test func nothingIsTrimmedWhenTheVideoIsBusyThroughout() {
    let ends = project().idleEnds(firstClipKeeps: keeps(0, 10), lastClipKeeps: keeps(0, 10))
    #expect(ends.isEmpty)
}
