import CoreGraphics
import Testing
@testable import ShotCore

@Test func portraitLabelSwapsSides() {
    #expect(AspectRatio.sixteenNine.label(portrait: true) == "9:16")
    #expect(AspectRatio.sixteenNine.label(portrait: false) == "16:9")
    #expect(AspectRatio.free.label(portrait: true) == "Free")
}

@Test func windowParsingFiltersLayerOwnerAndSize() {
    func entry(_ id: Int, layer: Int, pid: Int, size: CGFloat) -> [String: Any] {
        [
            kCGWindowNumber as String: id, kCGWindowLayer as String: layer, kCGWindowOwnerPID as String: pid,
            kCGWindowBounds as String: CGRect(x: 0, y: 0, width: size, height: size).dictionaryRepresentation,
        ]
    }
    let parsed = WindowInfo.parse([entry(1, layer: 0, pid: 5, size: 100), entry(2, layer: 25, pid: 5, size: 100), entry(3, layer: 0, pid: 99, size: 100), entry(4, layer: 0, pid: 5, size: 20)], excludingPID: 99)
    #expect(parsed.map(\.windowID) == [1])
}

@Test func windowListKeepsTheNamedWindowsOfTheExcludedProcess() {
    let square = CGRect(x: 0, y: 0, width: 100, height: 100)
    let list = [windowEntry(1, frame: square), windowEntry(2, frame: square), windowEntry(3, layer: 25, frame: square)]
    #expect(WindowInfo.parse(list, excludingPID: 5, keeping: [2, 3]).map(\.windowID) == [2])
}

@Test func windowParsingKeepsTheAppAndTitleWhenGiven() throws {
    var entry: [String: Any] = [
        kCGWindowNumber as String: 1, kCGWindowLayer as String: 0, kCGWindowOwnerPID as String: 5,
        kCGWindowBounds as String: CGRect(x: 0, y: 0, width: 100, height: 100).dictionaryRepresentation,
    ]
    let untitled = try #require(WindowInfo.parse([entry], excludingPID: 99).first)
    #expect(untitled.ownerName == nil && untitled.title == nil)
    entry[kCGWindowOwnerName as String] = "Simulator"
    entry[kCGWindowName as String] = "iPhone 17 Pro"
    let titled = try #require(WindowInfo.parse([entry], excludingPID: 99).first)
    #expect(titled.ownerName == "Simulator")
    #expect(titled.title == "iPhone 17 Pro")
}

private func windowEntry(_ id: Int, layer: Int = 0, frame: CGRect) -> [String: Any] {
    [
        kCGWindowNumber as String: id, kCGWindowLayer as String: layer, kCGWindowOwnerPID as String: 5,
        kCGWindowBounds as String: frame.dictionaryRepresentation,
    ]
}

@Test func aSharingBorderThatClicksPassThroughIsNotPickedOverTheWindowItSurrounds() {
    let frame = CGRect(x: 100, y: 50, width: 800, height: 600)
    let list = [windowEntry(9, layer: 25, frame: CGRect(x: 0, y: 0, width: 1000, height: 30)), windowEntry(1, frame: frame), windowEntry(2, frame: frame)]
    let order: [UInt32] = [9, 1, 2]
    var asked: [UInt32] = []
    let windows = WindowInfo.withoutClickThrough(WindowInfo.parse(list, excludingPID: 99), in: list) { _, below in
        asked.append(below)
        let next = (order.firstIndex(of: below) ?? -1) + 1
        return order[next...].first { $0 != 1 }
    }
    #expect(asked.prefix(3) == [9, 9, 9])
    #expect(windows.map(\.windowID) == [2])
    #expect(WindowInfo.topmost(at: CGPoint(x: 500, y: 300), in: windows)?.windowID == 2)
}

@Test func aWindowWithAHoleInItsMiddleIsStillPicked() {
    let list = [windowEntry(1, frame: CGRect(x: 0, y: 0, width: 400, height: 400)), windowEntry(2, frame: CGRect(x: 0, y: 0, width: 400, height: 400))]
    let windows = WindowInfo.withoutClickThrough(WindowInfo.parse(list, excludingPID: 99), in: list) { point, below in
        below == 0 && point.x != 200 ? 1 : 2
    }
    #expect(windows.map(\.windowID) == [1, 2])
}

@Test func aWindowIsKeptWhenMacOSCannotSayWhatAClickHits() {
    let list = [windowEntry(1, frame: CGRect(x: -5000, y: 0, width: 400, height: 400))]
    let windows = WindowInfo.withoutClickThrough(WindowInfo.parse(list, excludingPID: 99), in: list) { _, _ in nil }
    #expect(windows.map(\.windowID) == [1])
}
