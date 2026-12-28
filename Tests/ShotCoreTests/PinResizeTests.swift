import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let screen = CGRect(x: 0, y: 0, width: 1600, height: 1000)
private let frame = CGRect(x: 600, y: 350, width: 400, height: 300)
private let pin = PinPlacement(frame: frame)
private let resize = PinResize(image: frame.size, opening: frame.size)

private let zoomedIn = CGRect(x: -0.25, y: -0.5, width: 2, height: 2)

private func close(_ a: CGRect, _ b: CGRect) -> Bool {
    abs(a.minX - b.minX) < 0.01 && abs(a.minY - b.minY) < 0.01 && abs(a.width - b.width) < 0.01 && abs(a.height - b.height) < 0.01
}

private func fills(_ placement: PinPlacement, ratio: CGFloat = 4 / 3) -> Bool {
    placement.drawn.insetBy(dx: -0.01, dy: -0.01).contains(placement.frame) && abs(placement.drawn.width / placement.drawn.height - ratio) < 0.001
}

@Test(arguments: [
    (CGPoint(x: 2, y: 2), .bottomLeft), (CGPoint(x: 398, y: 2), .bottomRight), (CGPoint(x: 398, y: 298), .topRight),
    (CGPoint(x: 2, y: 298), .topLeft), (CGPoint(x: 200, y: 3), .bottom), (CGPoint(x: 200, y: 297), .top),
    (CGPoint(x: 3, y: 150), .left), (CGPoint(x: 397, y: 150), .right), (CGPoint(x: 200, y: 150), .move),
] as [(CGPoint, RegionHandle)])
func aPinResizesFromItsEdgesAndMovesFromItsMiddle(point: CGPoint, expected: RegionHandle) {
    #expect(PinResize.handle(at: point, in: frame.size) == expected)
}

@Test func theSmallestPinCanStillBeMovedFromItsMiddle() {
    #expect(PinResize.handle(at: CGPoint(x: 50, y: 25), in: CGSize(width: 100, height: 50)) == .move)
}

@Test(arguments: [RegionHandle.topLeft, .topRight, .bottomLeft, .bottomRight])
func draggingACornerKeepsTheShapeThePictureAndTheOppositeCorner(handle: RegionHandle) {
    let start = PinPlacement(frame: frame, picture: zoomedIn)
    let outward = CGVector(
        dx: [.topLeft, .bottomLeft].contains(handle) ? -80 : 80,
        dy: [.bottomLeft, .bottomRight].contains(handle) ? -60 : 60
    )
    let larger = resize.dragged(start, by: outward, handle: handle, in: screen)
    #expect(abs(larger.frame.width - 480) < 0.01 && abs(larger.frame.height - 360) < 0.01)
    #expect(larger.frame.insetBy(dx: -0.01, dy: -0.01).contains(frame))
    #expect(larger.picture == start.picture)
}

@Test(arguments: [
    (RegionHandle.left, CGVector(dx: 100, dy: 40), CGRect(x: 700, y: 350, width: 300, height: 300)),
    (.right, CGVector(dx: -100, dy: 40), CGRect(x: 600, y: 350, width: 300, height: 300)),
    (.top, CGVector(dx: 40, dy: -100), CGRect(x: 600, y: 350, width: 400, height: 200)),
    (.bottom, CGVector(dx: 40, dy: 100), CGRect(x: 600, y: 450, width: 400, height: 200)),
])
func pullingASideInCutsThePictureThereAndLeavesTheRestStill(handle: RegionHandle, delta: CGVector, expected: CGRect) {
    let cut = resize.dragged(pin, by: delta, handle: handle, in: screen)
    #expect(close(cut.frame, expected))
    #expect(close(cut.drawn, frame))
}

@Test(arguments: [RegionHandle.left, .right, .top, .bottom])
func pullingASideOutChangesOneSideAndThePictureStillFillsThePin(handle: RegionHandle) {
    let sideways = handle == .left || handle == .right
    let out = CGVector(dx: handle == .left ? -200 : 200, dy: handle == .bottom ? -200 : 200)
    let larger = resize.dragged(pin, by: out, handle: handle, in: screen)
    #expect(abs(larger.frame.width - (sideways ? 600 : 400)) < 0.01)
    #expect(abs(larger.frame.height - (sideways ? 300 : 500)) < 0.01)
    #expect(fills(larger))
}

@Test(arguments: [CGSize(width: 400, height: 300), CGSize(width: 125, height: 500), CGSize(width: 800, height: 100)])
func aPinNeverShrinksPastItsBarOrGrowsPastTheScreen(size: CGSize) {
    let resize = PinResize(image: size, opening: size)
    let start = PinPlacement(frame: CGRect(origin: CGPoint(x: 300, y: 200), size: size))
    for handle in RegionHandle.allCases where handle != .move {
        for reach in [-5000.0, 5000] {
            let end = resize.dragged(start, by: CGVector(dx: reach, dy: reach), handle: handle, in: screen)
            #expect(end.frame.width >= 99.99 && end.frame.height >= 49.99)
            #expect(end.frame.width <= screen.width + 0.01 && end.frame.height <= screen.height + 0.01)
            #expect(fills(end, ratio: size.width / size.height))
        }
    }
}

@Test func aPictureCaughtPastItsEdgeSettlesToFillThePin() {
    let pulled = PinPlacement(frame: frame, picture: CGRect(x: 0.2, y: -1.5, width: 2, height: 2)).filled
    #expect(fills(pulled))
    #expect(abs(pulled.picture.width - 2) < 0.001)
    #expect(fills(PinPlacement(frame: frame, picture: CGRect(x: 0.1, y: 0.1, width: 0.8, height: 0.8)).filled))
}

@Test func resettingShowsTheWholePictureAtTheSizeItOpenedAt() {
    let cut = resize.dragged(pin, by: CGVector(dx: -100, dy: 0), handle: .right, in: screen)
    let reset = resize.reset(PinPlacement(frame: cut.frame, picture: zoomedIn), in: screen)
    #expect(reset.frame.size == frame.size)
    #expect(reset.picture == PinPlacement.whole)
}

@Test func aPinGrowsAwayFromTheScreensEdgeInsteadOfPastIt() {
    let corner = PinPlacement(frame: CGRect(x: 10, y: 690, width: 400, height: 300))
    let larger = resize.scaled(corner, by: 1.5, in: screen)
    #expect(larger.frame.width == 600)
    #expect(screen.contains(larger.frame))
}

@Test func aPinPartlyOffScreenDoesNotJumpBackWhenResized() {
    let hanging = PinPlacement(frame: CGRect(x: -200, y: 350, width: 400, height: 300))
    #expect(resize.scaled(hanging, by: 1, in: screen) == hanging)
    #expect(close(resize.dragged(hanging, by: .zero, handle: .right, in: screen).frame, hanging.frame))
}

@Test func aSliverThatOpensSmallerThanTheMinimumKeepsItsSize() {
    let image = CGSize(width: 10000, height: 10)
    let start = PinPlacement(frame: CGRect(origin: .zero, size: PinLayout.size(for: image, in: screen)))
    let sliver = PinResize(image: image, opening: start.frame.size)
    #expect(close(sliver.scaled(start, by: 0.5, in: screen).frame, start.frame))
}
