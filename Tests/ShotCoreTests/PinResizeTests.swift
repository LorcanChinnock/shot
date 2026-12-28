import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let screen = CGRect(x: 0, y: 0, width: 1600, height: 1000)
private let pin = CGRect(x: 600, y: 350, width: 400, height: 300)
private let resize = PinResize(image: CGSize(width: 400, height: 300), opening: pin.size)

@Test(arguments: [
    (CGPoint(x: 2, y: 2), .bottomLeft), (CGPoint(x: 398, y: 2), .bottomRight), (CGPoint(x: 398, y: 298), .topRight),
    (CGPoint(x: 2, y: 298), .topLeft), (CGPoint(x: 200, y: 3), .bottom), (CGPoint(x: 200, y: 297), .top),
    (CGPoint(x: 3, y: 150), .left), (CGPoint(x: 397, y: 150), .right), (CGPoint(x: 200, y: 150), .move),
] as [(CGPoint, RegionHandle)])
func aPinResizesFromItsEdgesAndMovesFromItsMiddle(point: CGPoint, expected: RegionHandle) {
    #expect(PinResize.handle(at: point, in: pin.size) == expected)
}

@Test func theSmallestPinCanStillBeMovedFromItsMiddle() {
    #expect(PinResize.handle(at: CGPoint(x: 50, y: 25), in: CGSize(width: 100, height: 50)) == .move)
}

@Test(arguments: RegionHandle.allCases.filter { $0 != .move })
func draggingAnEdgeKeepsTheShapeAndTheOppositeSide(handle: RegionHandle) {
    let outward = CGVector(
        dx: [.left, .topLeft, .bottomLeft].contains(handle) ? -80 : 80,
        dy: [.bottom, .bottomLeft, .bottomRight].contains(handle) ? -60 : 60
    )
    let larger = resize.frame(pin, dragging: handle, by: outward, in: screen)
    #expect(larger.width > pin.width)
    #expect(abs(larger.width / larger.height - 4 / 3) < 0.001)
    #expect(larger.insetBy(dx: -0.01, dy: -0.01).contains(pin))
    let opposite = CGPoint(x: pin.midX * 2 - handle.anchor(in: pin).x, y: pin.midY * 2 - handle.anchor(in: pin).y)
    let after = CGPoint(x: larger.midX * 2 - handle.anchor(in: larger).x, y: larger.midY * 2 - handle.anchor(in: larger).y)
    #expect(abs(opposite.x - after.x) < 0.01 && abs(opposite.y - after.y) < 0.01)
}

@Test(arguments: [CGSize(width: 400, height: 300), CGSize(width: 125, height: 500), CGSize(width: 800, height: 100)])
func aPinStopsShrinkingWhileItsBarFitsAndGrowingAtTheScreen(size: CGSize) {
    let resize = PinResize(image: size, opening: size)
    let start = CGRect(origin: CGPoint(x: 300, y: 200), size: size)
    let small = resize.frame(start, dragging: .bottomRight, by: CGVector(dx: -5000, dy: 5000), in: screen)
    #expect(small.width >= 99.99 && small.height >= 49.99)
    #expect(small.width < size.width)
    let pinched = resize.frame(start, scaledBy: 0.001, around: CGPoint(x: start.midX, y: start.midY), in: screen)
    #expect(abs(pinched.width - small.width) < 0.01)
    let large = resize.frame(start, dragging: .bottomRight, by: CGVector(dx: 5000, dy: -5000), in: screen)
    #expect(large.width <= screen.width + 0.01 && large.height <= screen.height + 0.01)
    #expect(large.width > size.width)
    let spread = resize.frame(start, scaledBy: 1000, around: CGPoint(x: start.midX, y: start.midY), in: screen)
    #expect(abs(spread.width - large.width) < 0.01)
}

@Test func pinchingKeepsThePointUnderThePointer() {
    let pointer = CGPoint(x: pin.minX + 100, y: pin.minY + 225)
    let larger = resize.frame(pin, scaledBy: 1.5, around: pointer, in: screen)
    #expect(larger == CGRect(x: 550, y: 237.5, width: 600, height: 450))
}

@Test func aPinGoesBackToTheSizeItOpenedAtInPlace() {
    let larger = resize.frame(pin, scaledBy: 2, around: CGPoint(x: pin.midX, y: pin.midY), in: screen)
    #expect(larger.size != pin.size)
    #expect(resize.openingSize(larger, in: screen) == pin)
}

@Test func aSliverThatOpensSmallerThanTheMinimumKeepsItsSize() {
    let size = PinLayout.size(for: CGSize(width: 10000, height: 10), in: screen)
    let sliver = PinResize(image: CGSize(width: 10000, height: 10), opening: size)
    let start = CGRect(origin: .zero, size: size)
    #expect(abs(sliver.frame(start, scaledBy: 1, around: .zero, in: screen).width - size.width) < 0.01)
}

@Test func aPinGrowsAwayFromTheScreensEdgeInsteadOfPastIt() {
    let corner = CGRect(x: 10, y: 690, width: 400, height: 300)
    let larger = resize.frame(corner, scaledBy: 1.5, around: CGPoint(x: corner.midX, y: corner.midY), in: screen)
    #expect(larger.width == 600)
    #expect(screen.contains(larger))
}

@Test func aPinPartlyOffScreenDoesNotJumpBackWhenResized() {
    let hanging = CGRect(x: -200, y: 350, width: 400, height: 300)
    #expect(resize.frame(hanging, scaledBy: 1, around: CGPoint(x: 0, y: 500), in: screen) == hanging)
}
