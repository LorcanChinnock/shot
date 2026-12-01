import CoreGraphics
import Testing
@testable import ShotCore

@Test func keyCodesMatchMacOSVirtualKeys() {
    #expect(KeyCode.a.rawValue == 0)
    #expect(KeyCode.four.rawValue == 21)
    #expect(KeyCode.returnKey.rawValue == 36)
    #expect(KeyCode.space.rawValue == 49)
    #expect(KeyCode.escape.rawValue == 53)
    #expect(KeyCode.keypadEnter.rawValue == 76)
    #expect(KeyCode.f1.rawValue == 122)
    #expect(KeyCode.upArrow.rawValue == 126)
    #expect(KeyCode(rawValue: 10) == nil)
    #expect(KeyCode(UInt32(36)) == .returnKey)
    #expect(KeyCode(UInt32(70_000)) == nil)
}

@Test func arrowKeysPointTheWayTheyShow() {
    func offset(_ key: KeyCode) -> [CGFloat]? { key.arrow(step: 10).map { [$0.right, $0.up] } }
    #expect(offset(.leftArrow) == [-10, 0])
    #expect(offset(.rightArrow) == [10, 0])
    #expect(offset(.downArrow) == [0, -10])
    #expect(offset(.upArrow) == [0, 10])
    #expect(KeyCode.space.arrow == nil)
    #expect(KeyCode.allCases.filter(\.isArrow).count == 4)
}

@Test func returnAndDeleteCoverBothKeys() {
    #expect(KeyCode.allCases.filter(\.isReturn) == [.returnKey, .keypadEnter])
    #expect(KeyCode.allCases.filter(\.isDelete) == [.delete, .forwardDelete])
}

@Test func everyKeyButKeypadEnterHasALabel() {
    #expect(KeyCode.allCases.filter { $0.label == nil } == [.keypadEnter])
    #expect(KeyCombo(key: .f1, modifiers: 0).keyLabel == "F1")
    #expect(KeyCombo(key: .keypadEnter, modifiers: 0).keyLabel == "#76")
    #expect(KeyCombo(keyCode: 10, modifiers: 0).keyLabel == "#10")
}
