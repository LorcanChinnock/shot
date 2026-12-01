import CoreGraphics
import Foundation

public enum AutoHideDock {
    static let padding: CGFloat = 25
    static let defaultTileSize: CGFloat = 64

    public static func height(autohide: Bool, orientation: String?, tileSize: CGFloat?) -> CGFloat? {
        guard autohide, orientation == nil || orientation == "bottom" else {
            return nil
        }
        return (tileSize ?? defaultTileSize) + padding
    }

    public static func visible(_ visible: CGRect, in bounds: CGRect, shownHeight height: CGFloat?) -> CGRect {
        guard let height, visible.minY < bounds.minY + height else {
            return visible
        }
        let bottom = bounds.minY + height
        return CGRect(x: visible.minX, y: bottom, width: visible.width, height: visible.maxY - bottom)
    }
}
