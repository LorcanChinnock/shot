import Foundation
import Testing
@testable import ShotCore

@Test(arguments: [false, true], [false, true])
func theSetupPanelShowsOnlyWhenAdjustingFirstOrHoldingOption(adjust: Bool, option: Bool) {
    let start = RecordingStart.after(adjustBeforeRecording: adjust, countdown: 0, optionHeld: option)
    #expect(start == RecordingStart(showsSetup: adjust || option, countdown: 0))
}

@Test(arguments: [(false, 3), (true, 5)])
func countdownAppliesWithOrWithoutTheSetupPanel(adjust: Bool, countdown: Int) {
    #expect(RecordingStart.after(adjustBeforeRecording: adjust, countdown: countdown, optionHeld: false) == RecordingStart(showsSetup: adjust, countdown: countdown))
}

@Test func unknownCountdownLengthsTurnTheCountdownOff() {
    #expect(RecordingStart.after(adjustBeforeRecording: false, countdown: 7, optionHeld: false).countdown == 0)
    #expect(RecordingStart.after(adjustBeforeRecording: false, countdown: -3, optionHeld: false).countdown == 0)
}
