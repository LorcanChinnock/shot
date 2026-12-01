import Foundation

public enum KeyboardArea {
    public static let minimumSide: CGFloat = 8
    public static let step: CGFloat = 10
    public static let fineStep: CGFloat = 1

    public static func start(at point: CGPoint, ratio: CGFloat?, in bounds: CGRect) -> CGRect {
        var width = min(240, bounds.width)
        var height = min(ratio.map { width / $0 } ?? 160, bounds.height)
        if let ratio, height * ratio < width {
            width = height * ratio
        }
        height = ratio.map { width / $0 } ?? height
        let rect = CGRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height)
        return moved(rect, dx: 0, dy: 0, in: bounds)
    }

    public static func moved(_ rect: CGRect, dx: CGFloat, dy: CGFloat, in bounds: CGRect) -> CGRect {
        var result = rect.offsetBy(dx: dx, dy: dy)
        result.origin.x = min(max(result.minX, bounds.minX), bounds.maxX - result.width)
        result.origin.y = min(max(result.minY, bounds.minY), bounds.maxY - result.height)
        return result
    }

    public static func resized(_ rect: CGRect, dw: CGFloat, dh: CGFloat, ratio: CGFloat?, in bounds: CGRect) -> CGRect {
        let maxWidth = bounds.maxX - rect.minX
        let maxHeight = bounds.maxY - rect.minY
        var width = rect.width + dw
        var height = rect.height + dh
        if let ratio {
            let portrait = rect.height > rect.width
            let shape = portrait ? 1 / ratio : ratio
            if dw != 0 {
                width = rect.width + dw
                height = width / shape
            } else {
                height = rect.height + dh
                width = height * shape
            }
            let fit = min(1, maxWidth / width, maxHeight / height)
            width *= fit
            height *= fit
            let floor = max(1, minimumSide / min(width, height))
            if floor > 1 {
                width *= floor
                height *= floor
            }
        } else {
            width = min(max(width, minimumSide), maxWidth)
            height = min(max(height, minimumSide), maxHeight)
        }
        return CGRect(x: rect.minX, y: rect.minY, width: width, height: height)
    }

    public static func stepped(_ rect: CGRect, right: CGFloat, up: CGFloat, resizing: Bool, ratio: CGFloat?, in bounds: CGRect) -> CGRect {
        guard resizing else {
            return moved(rect, dx: right, dy: -up, in: bounds)
        }
        func mirrored(_ r: CGRect) -> CGRect {
            CGRect(x: r.minX, y: bounds.minY + bounds.maxY - r.maxY, width: r.width, height: r.height)
        }
        let landscape = ratio.map { max($0, 1 / $0) }
        return mirrored(resized(mirrored(rect), dw: right, dh: up, ratio: landscape, in: bounds))
    }
}
