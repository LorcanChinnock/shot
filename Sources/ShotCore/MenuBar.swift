import CoreGraphics
import Foundation

public enum MenuBar {
    public static func height(screenFrame: CGRect, visibleFrame: CGRect, safeAreaTop: CGFloat) -> CGFloat {
        max(screenFrame.maxY - visibleFrame.maxY, safeAreaTop)
    }

    public static func frameBelow(screenFrame: CGRect, height: CGFloat) -> CGRect {
        CGRect(x: screenFrame.minX, y: screenFrame.minY, width: screenFrame.width, height: screenFrame.height - height)
    }

    public static func showsIcon(setting: Bool, isCountingDown: Bool, isRecording: Bool, updatePending: Bool) -> Bool {
        setting || isCountingDown || isRecording || updatePending
    }
}
