import CoreGraphics
import Foundation

public enum AreaHandles {
    public static let diameter: CGFloat = 10
    static let middleMinimum: CGFloat = 48
    static let cornerMinimum: CGFloat = 12

    public static func points(around rect: CGRect) -> [CGPoint] {
        if rect.width < cornerMinimum, rect.height < cornerMinimum {
            return []
        }
        var points = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY),
        ]
        if rect.width >= middleMinimum {
            points += [CGPoint(x: rect.midX, y: rect.minY), CGPoint(x: rect.midX, y: rect.maxY)]
        }
        if rect.height >= middleMinimum {
            points += [CGPoint(x: rect.minX, y: rect.midY), CGPoint(x: rect.maxX, y: rect.midY)]
        }
        return points
    }
}

public enum AreaLabelPlacement {
    public static let gap: CGFloat = 14
    public static let margin: CGFloat = 8

    public static func frame(of size: CGSize, for area: CGRect, in bounds: CGRect, avoiding: [CGRect] = []) -> CGRect {
        let room = bounds.insetBy(dx: margin, dy: margin)
        let x = min(max(area.minX, room.minX), max(room.maxX - size.width, room.minX))
        let candidates = [
            CGRect(x: x, y: area.maxY + gap, width: size.width, height: size.height),
            CGRect(x: x, y: area.minY - gap - size.height, width: size.width, height: size.height),
        ]
        for candidate in candidates where room.contains(candidate) && !avoiding.contains(where: { $0.intersects(candidate) }) {
            return candidate
        }
        let top = min(area.maxY, room.maxY) - margin - size.height
        return CGRect(x: min(max(area.minX + margin, room.minX), max(room.maxX - size.width, room.minX)), y: max(top, room.minY), width: size.width, height: size.height)
    }
}

public enum Loupe {
    public static let cells = 11
    public static let side: CGFloat = 132
    public static let offset: CGFloat = 22
    static let margin: CGFloat = 8

    public static func pixel(at point: CGPoint, viewHeight: CGFloat, scale: CGFloat, imageSize: CGSize) -> (x: Int, y: Int) {
        let x = Int((point.x * scale).rounded(.down))
        let y = Int(((viewHeight - point.y) * scale).rounded(.down))
        return (min(max(x, 0), max(Int(imageSize.width) - 1, 0)), min(max(y, 0), max(Int(imageSize.height) - 1, 0)))
    }

    public static func source(around pixel: (x: Int, y: Int)) -> CGRect {
        let half = cells / 2
        return CGRect(x: pixel.x - half, y: pixel.y - half, width: cells, height: cells)
    }

    public static func destination(of source: CGRect, imageSize: CGSize, in loupe: CGRect) -> (crop: CGRect, rect: CGRect)? {
        let visible = source.intersection(CGRect(origin: .zero, size: imageSize))
        guard !visible.isNull, visible.width > 0, visible.height > 0 else {
            return nil
        }
        let cell = loupe.width / CGFloat(cells)
        let rect = CGRect(
            x: loupe.minX + (visible.minX - source.minX) * cell,
            y: loupe.maxY - (visible.maxY - source.minY) * cell,
            width: visible.width * cell,
            height: visible.height * cell
        )
        return (visible, rect)
    }

    public static func frame(side: CGFloat, outset: CGFloat, at pointer: CGPoint, right: Bool, up: Bool, in bounds: CGRect, avoiding: [CGRect] = []) -> CGRect {
        let room = bounds.insetBy(dx: margin + outset, dy: margin + outset)
        func frame(_ right: Bool, _ up: Bool) -> CGRect {
            CGRect(
                x: right ? pointer.x + offset : pointer.x - offset - side,
                y: up ? pointer.y + offset : pointer.y - offset - side,
                width: side, height: side
            )
        }
        let candidates = [frame(right, up), frame(!right, up), frame(right, !up), frame(!right, !up)]
        let onScreen = candidates.filter { room.contains($0) }
        if let clear = onScreen.first(where: { candidate in !avoiding.contains { $0.intersects(candidate.insetBy(dx: -outset, dy: -outset)) } }) {
            return clear
        }
        if let first = onScreen.first {
            return first
        }
        var first = candidates[0]
        first.origin.x = min(max(first.minX, room.minX), room.maxX - side)
        first.origin.y = min(max(first.minY, room.minY), room.maxY - side)
        return first
    }
}
