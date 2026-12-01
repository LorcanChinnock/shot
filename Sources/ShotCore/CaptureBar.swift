import CoreGraphics
import Foundation

public struct CaptureBarLayout: Equatable, Sendable {
    public static let padding: CGFloat = 6
    public static let gap: CGFloat = 4
    public static let dividerMargin: CGFloat = 4

    public let frames: [[CGRect]]
    public let dividers: [CGFloat]
    public let size: CGSize

    public init(groups: [[CGFloat]], height: CGFloat) {
        var frames: [[CGRect]] = []
        var dividers: [CGFloat] = []
        var x = Self.padding
        for group in groups where !group.isEmpty {
            if !frames.isEmpty {
                x += Self.dividerMargin
                dividers.append(x)
                x += 1 + Self.dividerMargin + Self.gap
            }
            var row: [CGRect] = []
            for width in group {
                row.append(CGRect(x: x, y: Self.padding, width: width, height: height))
                x += width + Self.gap
            }
            frames.append(row)
        }
        let width = frames.isEmpty ? Self.padding * 2 : x - Self.gap + Self.padding
        self.frames = frames
        self.dividers = dividers
        size = CGSize(width: width, height: height + Self.padding * 2)
    }
}
