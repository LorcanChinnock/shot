import CoreGraphics
@testable import ShotCore
import Testing

@Test func captureBarLaysOutGroupsInOrderWithADividerBetweenEach() {
    let widths: [[CGFloat]] = [[80, 38], [34], [34, 34]]
    let layout = CaptureBarLayout(groups: widths, height: 34)
    #expect(layout.frames.map { $0.map(\.width) } == widths)
    let all = layout.frames.flatMap { $0 }
    #expect(all.allSatisfy { $0.height == 34 && $0.minY == CaptureBarLayout.padding })
    #expect(zip(all, all.dropFirst()).allSatisfy { $0.maxX < $1.minX })
    #expect(all.first?.minX == CaptureBarLayout.padding)
    #expect(layout.dividers.count == widths.count - 1)
    for (index, divider) in layout.dividers.enumerated() {
        let before = layout.frames[index].last?.maxX ?? 0, after = layout.frames[index + 1].first?.minX ?? 0
        #expect(before < divider && divider + 1 < after)
    }
    #expect(layout.size == CGSize(width: (all.last?.maxX ?? 0) + CaptureBarLayout.padding, height: 34 + CaptureBarLayout.padding * 2))
}

@Test func captureBarSkipsEmptyGroups() {
    let layout = CaptureBarLayout(groups: [[50], [], [34]], height: 34)
    #expect(layout.frames.count == 2)
    #expect(layout.dividers.count == 1)
    #expect(layout.size == CaptureBarLayout(groups: [[50], [34]], height: 34).size)
}

@Test func captureBarWithNothingIsJustPadding() {
    let layout = CaptureBarLayout(groups: [], height: 34)
    #expect(layout.frames.isEmpty)
    #expect(layout.size == CGSize(width: CaptureBarLayout.padding * 2, height: 34 + CaptureBarLayout.padding * 2))
}
