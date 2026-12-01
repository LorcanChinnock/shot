import CoreGraphics
import Testing
@testable import ShotCore

private let video = CGSize(width: 640, height: 360)
private let inset = CGSize(width: 64, height: 20)

@Test func transformRotateHandleSitsAboveASmallClip() {
    let handle = TransformHandles.rotateHandle(center: CGPoint(x: 320, y: 180), topMiddle: CGVector(dx: 0, dy: -100), rotation: 0, video: video, inset: inset)
    #expect(!handle.flipped)
    #expect(handle.point == CGPoint(x: 320, y: 58))
}

@Test func transformRotateHandleStepsInsideAClipFillingTheFrame() {
    let handle = TransformHandles.rotateHandle(center: CGPoint(x: 320, y: 180), topMiddle: CGVector(dx: 0, dy: -180), rotation: 0, video: video, inset: inset)
    #expect(handle.flipped)
    #expect(handle.point == CGPoint(x: 320, y: 22))
}

@Test func transformRotateHandleTurnsWithTheClip() {
    let handle = TransformHandles.rotateHandle(center: CGPoint(x: 320, y: 180), topMiddle: CGVector(dx: 0, dy: -50), rotation: .pi / 2, video: video, inset: inset)
    #expect(!handle.flipped)
    #expect(abs(handle.point.x - 392) < 0.001 && abs(handle.point.y - 180) < 0.001)
}
