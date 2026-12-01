import CoreGraphics
import Foundation

public enum ScrollCaptureStatus: Equatable, Sendable {
    case ready
    case live
    case tooFar
    case changing
    case notEnough
    case sizeLimit

    public var heading: String {
        switch self {
        case .ready: String(localized: "Start scrolling")
        case .live, .tooFar, .changing, .notEnough: String(localized: "Keep scrolling")
        case .sizeLimit: String(localized: "Full size")
        }
    }

    public var detail: String {
        switch self {
        case .ready: String(localized: "Scroll the content in any direction.")
        case .live, .tooFar, .changing, .notEnough: String(localized: "Scroll in any direction. Hatched parts aren't captured yet.")
        case .sizeLimit: String(localized: "The image is as big as Shot can stitch. Press Return to save it.")
        }
    }

    public var warning: (title: String, advice: String)? {
        switch self {
        case .tooFar: (String(localized: "Scrolled too far"), String(localized: "Scroll back a little and carry on."))
        case .changing: (String(localized: "Can't line up"), String(localized: "Something in the area keeps changing. Pause it or scroll past it."))
        case .notEnough: (String(localized: "Nothing to line up"), String(localized: "Include some text or an image, or pick another area."))
        case .ready, .live, .sizeLimit: nil
        }
    }

    public var isWarning: Bool {
        switch self {
        case .tooFar, .changing, .notEnough: true
        case .ready, .live, .sizeLimit: false
        }
    }
}

public struct ScrollCaptureLimits: Sendable {
    public var maxSide: Int
    public var maxPixels: Int

    public init(maxSide: Int, maxPixels: Int) {
        self.maxSide = maxSide
        self.maxPixels = maxPixels
    }

    public static let standard = ScrollCaptureLimits(maxSide: 30_000, maxPixels: 100_000_000)
}

public enum ScrollCapturePanelPlacement {
    public static func origin(for size: CGSize, region: CGRect, visible: CGRect, gap: CGFloat = 14, margin: CGFloat = 8) -> CGPoint {
        let room = visible.insetBy(dx: margin, dy: margin)
        func clamp(_ origin: CGPoint) -> CGPoint {
            CGPoint(
                x: min(max(origin.x, room.minX), room.maxX - size.width),
                y: min(max(origin.y, room.minY), room.maxY - size.height)
            )
        }
        let top = region.maxY - size.height
        if region.maxX + gap + size.width <= room.maxX {
            return clamp(CGPoint(x: region.maxX + gap, y: top))
        }
        if region.minX - gap - size.width >= room.minX {
            return clamp(CGPoint(x: region.minX - gap - size.width, y: top))
        }
        if region.minY - gap - size.height >= room.minY {
            return clamp(CGPoint(x: region.minX, y: region.minY - gap - size.height))
        }
        if region.maxY + gap + size.height <= room.maxY {
            return clamp(CGPoint(x: region.minX, y: region.maxY + gap))
        }
        return clamp(CGPoint(x: region.maxX - gap - size.width, y: region.minY + gap))
    }
}
