import CoreGraphics
@testable import ShotCore
import Testing

@Test func captureBarLaysOutGroupsWithDividers() {
    let layout = CaptureBarLayout(groups: [[80, 38], [34], [34, 34]], height: 34)
    #expect(layout.frames[0] == [CGRect(x: 6, y: 6, width: 80, height: 34), CGRect(x: 90, y: 6, width: 38, height: 34)])
    #expect(layout.dividers == [136, 187])
    #expect(layout.frames[1] == [CGRect(x: 145, y: 6, width: 34, height: 34)])
    #expect(layout.frames[2].map(\.minX) == [196, 234])
    #expect(layout.size == CGSize(width: 274, height: 46))
}

@Test func captureBarSkipsEmptyGroups() {
    let layout = CaptureBarLayout(groups: [[50], [], [34]], height: 34)
    #expect(layout.frames.count == 2)
    #expect(layout.dividers == [64])
    #expect(layout.size.width == 113)
}

@Test func captureBarWithNothingIsJustPadding() {
    let layout = CaptureBarLayout(groups: [], height: 34)
    #expect(layout.frames.isEmpty)
    #expect(layout.size == CGSize(width: 12, height: 46))
}
