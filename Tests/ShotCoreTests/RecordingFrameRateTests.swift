import Testing
@testable import ShotCore

@Test(arguments: [
    (60, [30, 60]), (120, [30, 60, 120]), (144, [30, 60, 120]), (0, [30, 60]), (50, [30, 60]),
])
func aDisplayOffers120OnlyWhenItRunsThatFast(displayRate: Int, offered: [Int]) {
    #expect(RecordingFrameRate.offered(maximumDisplayRate: displayRate) == offered)
}

@Test(arguments: [
    (120, 120, 120), (60, 120, 60), (30, 60, 30),
    (120, 60, 60), (120, 100, 60),
    (60, 50, 60), (60, 0, 60), (30, 24, 30),
    (0, 120, 60), (90, 120, 60),
])
func recordingUsesTheSettingWhenTheDisplayAllowsItElse60(setting: Int, displayRate: Int, effective: Int) {
    #expect(RecordingFrameRate.effective(setting: setting, displayRate: displayRate) == effective)
}

@Test func onlyRecordingsAbove60FpsUseHEVC() {
    #expect(!RecordingFrameRate.usesHEVC(fps: 30))
    #expect(!RecordingFrameRate.usesHEVC(fps: 60))
    #expect(RecordingFrameRate.usesHEVC(fps: 120))
}

@Test(arguments: [
    (60, 120, [30, 60, 120]), (120, 120, [30, 60, 120]), (60, 60, [30, 60]),
    (120, 90, [30, 60, 120]), (60, 0, [30, 60]),
])
func aStored120StaysSelectableButAnUnknownRateIsNotOffered(displayRate: Int, current: Int, selectable: [Int]) {
    #expect(RecordingFrameRate.selectable(maximumDisplayRate: displayRate, current: current) == selectable)
}
