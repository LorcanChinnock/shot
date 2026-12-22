import CoreGraphics
import Foundation

public enum OverlayBarPlacement: Sendable, Equatable {
    case bottom
    case top
    case hidden

    public enum Aim: Sendable, Equatable {
        case area(CGRect)
        case target(CGRect)
    }

    static let inset: CGFloat = 16
    static let clearance: CGFloat = 8
    static let coveredShare: CGFloat = 0.25

    public func frame(of size: CGSize, visible: CGRect) -> CGRect? {
        let x = (visible.midX - size.width / 2).rounded()
        switch self {
        case .bottom:
            return CGRect(x: x, y: visible.minY + Self.inset, width: size.width, height: size.height)
        case .top:
            return CGRect(x: x, y: visible.maxY - Self.inset - size.height, width: size.width, height: size.height)
        case .hidden:
            return nil
        }
    }

    public static func placement(for size: CGSize, visible: CGRect, avoiding aim: Aim?, camera: CGRect? = nil, dragging: Bool, current: Self, pointerOnBar: Bool) -> Self {
        if dragging {
            return .hidden
        }
        if pointerOnBar, current != .hidden {
            return current
        }
        let clearOfAim = [Self.bottom, .top].filter { edge in
            guard let frame = edge.frame(of: size, visible: visible) else {
                return false
            }
            return aim.map { !blocks(frame.insetBy(dx: -clearance, dy: -clearance), $0) } ?? true
        }
        let clearOfCamera = clearOfAim.first { edge in
            guard let camera, let frame = edge.frame(of: size, visible: visible) else {
                return true
            }
            return !frame.insetBy(dx: -clearance, dy: -clearance).intersects(camera)
        }
        return clearOfCamera ?? clearOfAim.first ?? .hidden
    }

    private static func blocks(_ frame: CGRect, _ aim: Aim) -> Bool {
        switch aim {
        case let .area(rect):
            return frame.intersects(rect)
        case let .target(rect):
            let overlap = frame.intersection(rect)
            guard !overlap.isNull, rect.width > 0, rect.height > 0 else {
                return false
            }
            return overlap.width * overlap.height > rect.width * rect.height * coveredShare
        }
    }
}
