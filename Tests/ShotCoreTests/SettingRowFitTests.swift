import CoreGraphics
import Testing
@testable import ShotCore

@Test(arguments: [
    (400, 200, 60, false),
    (260, 200, 30, false), (240, 200, 30, true),
    (340, 200, 500, false), (330, 200, 500, true),
    (240, 260, 40, true),
] as [(CGFloat, CGFloat, CGFloat, Bool)])
func aRowStacksOnlyWhenItsNameCantFitBesideTheControlUpToTheWrappingMinimum(width: CGFloat, controlWidth: CGFloat, titleWidth: CGFloat, stacks: Bool) {
    #expect(SettingRowFit.stacks(width: width, controlWidth: controlWidth, titleWidth: titleWidth, spacing: 16) == stacks)
}
