import Testing
@testable import ShotCore

struct CountdownRingTests {
    @Test(arguments: [(5, 5, 1.0), (0, 5, 0.0), (3, 5, 0.6), (7, 5, 1.0), (-1, 5, 0.0), (3, 0, 0.0)])
    func theRingShowsTheShareOfSecondsLeftWithinRange(remaining: Int, total: Int, fraction: Double) {
        #expect(abs(CountdownRing.fraction(remaining: remaining, of: total) - fraction) < 1e-9)
    }

    @Test func drainsOneSecondEachTick() {
        #expect(CountdownRing.target(remaining: 3, of: 3) == CountdownRing.fraction(remaining: 2, of: 3))
        #expect(CountdownRing.target(remaining: 1, of: 10) == 0)
    }
}
