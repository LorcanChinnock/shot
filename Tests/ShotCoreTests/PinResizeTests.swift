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

@Test(arguments: [CGSize(width: 400, height: 300), CGSize(width: 100, height: 50), CGSize(width: 300, height: 6)])
func everyPointResizesExactlyWhereItsPointerZoneIs(size: CGSize) {
    let handles = RegionHandle.allCases
    for x in stride(from: 0.25, to: size.width, by: 0.5) {
        for y in stride(from: 0.25, to: size.height, by: 0.5) {
            let point = CGPoint(x: x, y: y)
            let zones = handles.filter { PinResize.zones(of: $0, in: size).contains { $0.contains(point) } }
            #expect(zones == [PinResize.handle(at: point, in: size)])
        }
    }
}

@Test func theOutermostPointsStillResize() {
    #expect(PinResize.handle(at: CGPoint(x: 200, y: 300), in: frame.size) == .top)
    #expect(PinResize.handle(at: CGPoint(x: 400, y: 150), in: frame.size) == .right)
    #expect(PinResize.handle(at: CGPoint(x: 0, y: 0), in: frame.size) == .bottomLeft)
}

@Test func aCornersZoneFollowsTheEdgeAndLeavesThePictureInsideIt() {
    #expect(PinResize.handle(at: CGPoint(x: 18, y: 4), in: frame.size) == .bottomLeft)
    #expect(PinResize.handle(at: CGPoint(x: 12, y: 12), in: frame.size) == .move)
}

@Test func theSmallestPinCanStillBeMovedFromItsMiddle() {
    #expect(PinResize.handle(at: CGPoint(x: 50, y: 25), in: CGSize(width: 100, height: 50)) == .move)
}

@Test(arguments: [RegionHandle.topLeft, .topRight, .bottomLeft, .bottomRight])
func scalingFromACornerKeepsTheShapeThePictureAndTheOppositeCorner(handle: RegionHandle) {
    let start = PinPlacement(frame: frame, picture: zoomedIn)
    let outward = CGVector(
        dx: [.topLeft, .bottomLeft].contains(handle) ? -80 : 80,
        dy: [.bottomLeft, .bottomRight].contains(handle) ? -60 : 60
    )
    let larger = resize.dragged(start, by: outward, handle: handle, scalingPicture: true, in: screen)
    #expect(abs(larger.frame.width - 480) < 0.01 && abs(larger.frame.height - 360) < 0.01)
    #expect(larger.frame.insetBy(dx: -0.01, dy: -0.01).contains(frame))
    #expect(larger.picture == start.picture)
}

@Test(arguments: [
    (RegionHandle.left, CGVector(dx: 100, dy: 40), CGRect(x: 700, y: 350, width: 300, height: 300)),
    (.right, CGVector(dx: -100, dy: 40), CGRect(x: 600, y: 350, width: 300, height: 300)),
    (.top, CGVector(dx: 40, dy: -100), CGRect(x: 600, y: 350, width: 400, height: 200)),
    (.bottom, CGVector(dx: 40, dy: 100), CGRect(x: 600, y: 450, width: 400, height: 200)),
    (.topLeft, CGVector(dx: 100, dy: -50), CGRect(x: 700, y: 350, width: 300, height: 250)),
    (.bottomRight, CGVector(dx: -100, dy: 50), CGRect(x: 600, y: 400, width: 300, height: 250)),
])
func pullingAnEdgeInCutsThePictureThereAndLeavesTheRestStill(handle: RegionHandle, delta: CGVector, expected: CGRect) {
    let cut = resize.dragged(pin, by: delta, handle: handle, in: screen)
    #expect(close(cut.frame, expected))
    #expect(close(cut.drawn, frame))
}

@Test func makingAPinBiggerAgainBringsBackWhatWasCut() {
    let cut = resize.dragged(pin, by: CGVector(dx: -100, dy: 50), handle: .bottomRight, in: screen)
    let back = resize.dragged(cut, by: CGVector(dx: 100, dy: -50), handle: .bottomRight, in: screen)
    #expect(close(back.frame, frame))
    #expect(close(back.drawn, frame))
}

@Test func aPlacementAndItsViewportAgree() {
    let image = CGSize(width: 800, height: 600)
    let zoomed = PinPlacement(frame: frame, picture: zoomedIn)
    let viewport = zoomed.viewport(of: image)
    #expect(viewport == Viewport(scale: 1, origin: CGPoint(x: -100, y: -150)))
    #expect(close(PinPlacement(frame: frame, showing: image, through: viewport).drawn, zoomed.drawn))
    let past = PinPlacement(frame: frame, showing: image, through: viewport.panned(by: CGVector(dx: 900, dy: 900)))
    #expect(fills(past))
    #expect(past.viewport(of: image).origin == .zero)
}

@Test(arguments: RegionHandle.allCases.filter { $0 != .move })
func resizingACroppedPinNeverZoomsAndStopsWhereThePictureEnds(handle: RegionHandle) {
    let zoomed = PinPlacement(frame: frame, picture: zoomedIn)
    let cut = PinPlacement(frame: frame, picture: CGRect(x: 0, y: -0.5, width: 1.5, height: 1.5))
    for start in [zoomed, cut] {
        for reach in [-5000.0, -60, 60, 5000] {
            let end = resize.dragged(start, by: CGVector(dx: reach, dy: reach), handle: handle, in: screen)
            #expect(close(end.drawn, start.drawn))
            #expect(start.drawn.insetBy(dx: -0.01, dy: -0.01).contains(end.frame))
        }
    }
}

@Test(arguments: [RegionHandle.left, .right, .top, .bottom])
func aSideOfAWholePinOnlyMovesInwards(handle: RegionHandle) {
    let out = CGVector(dx: handle == .left ? -200 : 200, dy: handle == .bottom ? -200 : 200)
    #expect(close(resize.dragged(pin, by: out, handle: handle, in: screen).frame, frame))
    #expect(!pin.hidesPicture(past: handle))
    #expect(PinPlacement(frame: frame, picture: zoomedIn).hidesPicture(past: handle))
}

@Test(arguments: [RegionHandle.topLeft, .topRight, .bottomLeft, .bottomRight])
func pullingACornerOfAWholePinOutMakesItBiggerAndStillWhole(handle: RegionHandle) {
    let left = [.topLeft, .bottomLeft].contains(handle), down = [.bottomLeft, .bottomRight].contains(handle)
    for out in [CGVector(dx: 80, dy: 60), CGVector(dx: 80, dy: 0), CGVector(dx: 0, dy: 60)] {
        let delta = CGVector(dx: left ? -out.dx : out.dx, dy: down ? -out.dy : out.dy)
        let larger = resize.dragged(pin, by: delta, handle: handle, in: screen)
        #expect(larger.frame.width > 410 && larger.showsWholePicture)
        #expect(close(larger.drawn, larger.frame))
        #expect(larger.frame.insetBy(dx: -0.01, dy: -0.01).contains(frame))
    }
}

@Test(arguments: [CGSize(width: 400, height: 300), CGSize(width: 125, height: 500), CGSize(width: 800, height: 100)])
func aPinNeverShrinksPastItsBarOrGrowsPastTheScreen(size: CGSize) {
    let resize = PinResize(image: size, opening: size)
    let start = PinPlacement(frame: CGRect(origin: CGPoint(x: 300, y: 200), size: size))
    for handle in RegionHandle.allCases where handle != .move {
        for (reach, scaling) in [(-5000.0, false), (5000, false), (-5000, true), (5000, true)] {
            let end = resize.dragged(start, by: CGVector(dx: reach, dy: reach), handle: handle, scalingPicture: scaling, in: screen)
            #expect(end.frame.width >= 99.99 && end.frame.height >= 49.99)
            #expect(end.frame.width <= screen.width + 0.01 && end.frame.height <= screen.height + 0.01)
            #expect(fills(end, ratio: size.width / size.height))
        }
    }
}

@Test func aPictureCaughtPastItsEdgeSettlesToFillThePin() {
    let pulled = PinPlacement(frame: frame, covering: PinPlacement(frame: frame, picture: CGRect(x: 0.2, y: -1.5, width: 2, height: 2)).drawn)
    #expect(fills(pulled))
    #expect(abs(pulled.picture.width - 2) < 0.001)
    #expect(fills(PinPlacement(frame: frame, covering: frame.insetBy(dx: 40, dy: 30))))
}

@Test func resettingShowsTheWholePictureAtTheSizeItOpenedAt() {
    let cut = resize.dragged(pin, by: CGVector(dx: -100, dy: 0), handle: .right, in: screen)
    let reset = resize.reset(PinPlacement(frame: cut.frame, picture: zoomedIn), in: screen)
    #expect(reset.frame.size == frame.size)
    #expect(close(reset.picture, PinPlacement.whole))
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
