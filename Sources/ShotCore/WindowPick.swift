import CoreGraphics
import Foundation

public enum WindowPickLabel {
    public enum Part: Sendable, Equatable {
        case icon
        case name
        case hint
    }

    public static let inset: CGFloat = 12
    public static let margin: CGFloat = 8
    public static let clearance: CGFloat = 12

    public static func layout(
        icon: CGSize, name: CGSize, hint: CGSize, spacing: CGFloat, target: CGRect, in bounds: CGRect, avoiding: [CGRect] = []
    ) -> [(part: Part, frame: CGRect)] {
        let visible = target.intersection(bounds)
        let room = visible.isNull ? .zero : visible.insetBy(dx: inset, dy: inset).standardized
        let options: [[(Part, CGSize)]] = [[(.icon, icon), (.name, name), (.hint, hint)], [(.name, name), (.hint, hint)], [(.name, name)]]
        func size(of parts: [(Part, CGSize)]) -> CGSize {
            CGSize(
                width: parts.map(\.1.width).max() ?? 0,
                height: parts.map(\.1.height).reduce(0, +) + spacing * CGFloat(max(parts.count - 1, 0))
            )
        }
        let parts = options.first { size(of: $0).width <= room.width && size(of: $0).height <= room.height } ?? options[2]
        let stack = frame(of: size(of: parts), centredOn: visible.isNull ? target : visible, in: bounds, avoiding: avoiding)
        var top = stack.maxY
        return parts.map { part, size in
            let rect = CGRect(x: (stack.midX - size.width / 2).rounded(), y: (top - size.height).rounded(), width: size.width, height: size.height)
            top -= size.height + spacing
            return (part, rect)
        }
    }

    static func frame(of size: CGSize, centredOn target: CGRect, in bounds: CGRect, avoiding: [CGRect]) -> CGRect {
        let room = bounds.insetBy(dx: margin, dy: margin)
        func clamped(_ rect: CGRect) -> CGRect {
            var rect = rect
            rect.origin.x = min(max(rect.minX, room.minX), max(room.maxX - rect.width, room.minX))
            rect.origin.y = min(max(rect.minY, room.minY), max(room.maxY - rect.height, room.minY))
            return rect
        }
        let centred = clamped(CGRect(
            x: (target.midX - size.width / 2).rounded(), y: (target.midY - size.height / 2).rounded(), width: size.width, height: size.height
        ))
        guard let blocker = avoiding.first(where: { $0.intersects(centred) }) else {
            return centred
        }
        let above = CGRect(x: centred.minX, y: blocker.maxY + clearance, width: size.width, height: size.height)
        let below = CGRect(x: centred.minX, y: blocker.minY - clearance - size.height, width: size.width, height: size.height)
        let fitting = [above, below]
            .filter { candidate in room.contains(candidate) && !avoiding.contains { $0.intersects(candidate) } }
            .sorted { abs($0.midY - target.midY) < abs($1.midY - target.midY) }
        return fitting.first ?? centred
    }
}

extension WindowInfo {
    public var pickName: String? {
        [title, ownerName].lazy.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }
}
