import ShotCore
import Testing

struct VoiceOverPaceTests {
    private let start = ContinuousClock.now

    @Test func firstMoveWaitsOnlyForTheTile() {
        var pace = VoiceOverPace()
        #expect(pace.nextMove(after: start) == start + VoiceOverPace.gridBuildsTileAllowance)
    }

    @Test func moveSoonAfterAnotherWaitsForVoiceOverToFinish() {
        var pace = VoiceOverPace()
        _ = pace.nextMove(after: start)
        let firstMove = start + .milliseconds(80)
        pace.moved(at: firstMove)
        #expect(pace.nextMove(after: start + .milliseconds(120)) == firstMove + VoiceOverPace.voiceOverFinishesMoveAllowance)
    }

    @Test func moveLongAfterAnotherWaitsOnlyForTheTile() {
        var pace = VoiceOverPace()
        _ = pace.nextMove(after: start)
        pace.moved(at: start + .milliseconds(80))
        let change = start + .seconds(2)
        #expect(pace.nextMove(after: change) == change + VoiceOverPace.gridBuildsTileAllowance)
    }

    @Test func heldKeyMovesOnlyOnceItPauses() {
        var pace = VoiceOverPace()
        _ = pace.nextMove(after: start)
        pace.moved(at: start + .milliseconds(80))
        let keyRepeat = Duration.milliseconds(90)
        for count in 1 ... 12 {
            let change = start + keyRepeat * count
            let move = pace.nextMove(after: change)
            #expect(move >= change + VoiceOverPace.repeatingKeysPause)
        }
    }
}
