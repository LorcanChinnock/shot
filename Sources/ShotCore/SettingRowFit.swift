import CoreGraphics

public enum SettingRowFit {
    public static let minimumTitleWidth: CGFloat = 120

    public static func stacks(width: CGFloat, controlWidth: CGFloat, titleWidth: CGFloat, spacing: CGFloat) -> Bool {
        width - controlWidth - spacing < min(titleWidth, minimumTitleWidth)
    }
}
