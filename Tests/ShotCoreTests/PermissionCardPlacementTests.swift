import CoreGraphics
import Testing
@testable import ShotCore

struct PermissionCardPlacementTests {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let card = CGSize(width: 300, height: 180)

    @Test(arguments: [(40.0, true), (820.0, false)] as [(CGFloat, Bool)])
    func sitsAboveABarAtTheBottomAndBelowABarAtTheTopCentredOnIt(barY: CGFloat, above: Bool) {
        let bar = CGRect(x: 520, y: barY, width: 400, height: 34)
        let placed = CGRect(origin: PermissionCardPlacement.origin(for: card, bar: bar, screen: screen), size: card)
        #expect(!placed.intersects(bar))
        #expect(above ? placed.minY > bar.maxY : placed.maxY < bar.minY)
        #expect(placed.midX == bar.midX)
        #expect(screen.contains(placed))
    }

    @Test func centresOnTheScreenWithoutABar() {
        let placed = CGRect(origin: PermissionCardPlacement.origin(for: card, bar: nil, screen: screen), size: card)
        #expect(placed.midX == screen.midX && placed.midY == screen.midY)
    }

    @Test func staysOnTheScreen() {
        let left = CGRect(x: -1280, y: 0, width: 1280, height: 800)
        let bar = CGRect(x: -1290, y: 40, width: 200, height: 34)
        let origin = PermissionCardPlacement.origin(for: card, bar: bar, screen: left)
        #expect(origin.x == -1272)
        #expect(origin.y == 90)
    }

    @Test func roundsToWholePoints() {
        let bar = CGRect(x: 520.5, y: 40.25, width: 401, height: 34)
        let origin = PermissionCardPlacement.origin(for: card, bar: bar, screen: screen)
        #expect(origin.x == origin.x.rounded())
        #expect(origin.y == origin.y.rounded())
    }
}
