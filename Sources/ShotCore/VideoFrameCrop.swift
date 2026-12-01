import Foundation

public enum VideoFrameCrop {
    public static let minimumSize: CGFloat = 16

    public static func outputRect(crop: CGRect?, canvas: CGSize) -> CGRect {
        let whole = CGRect(origin: .zero, size: CGSize(width: max(2, (canvas.width / 2).rounded() * 2), height: max(2, (canvas.height / 2).rounded() * 2)))
        guard let crop else {
            return whole
        }
        let kept = crop.standardized.intersection(CGRect(origin: .zero, size: canvas))
        guard !kept.isNull else {
            return whole
        }
        let x = kept.minX.rounded(), y = kept.minY.rounded()
        let width = max(2, evenFloor(min(kept.maxX, canvas.width) - x))
        let height = max(2, evenFloor(min(kept.maxY, canvas.height) - y))
        return CGRect(x: x, y: y, width: width, height: height)
    }

    public static func normalized(_ crop: CGRect?, canvas: CGSize) -> CGRect? {
        guard let crop else {
            return nil
        }
        let kept = crop.standardized.intersection(CGRect(origin: .zero, size: canvas))
        guard !kept.isNull, kept.width >= minimumSize, kept.height >= minimumSize else {
            return nil
        }
        let output = outputRect(crop: kept, canvas: canvas)
        let everything = outputRect(crop: CGRect(origin: .zero, size: canvas), canvas: canvas)
        return output == everything || output == outputRect(crop: nil, canvas: canvas) ? nil : output
    }

    private static func evenFloor(_ value: CGFloat) -> CGFloat {
        let whole = value.rounded(.down)
        return whole - whole.truncatingRemainder(dividingBy: 2)
    }
}

extension ImageCrop {
    public func keptRect(in size: CGSize) -> CGRect {
        let left = min(max(left, 0), 1), top = min(max(top, 0), 1)
        let width = max(size.width * (1 - left - min(max(right, 0), 1)), 1)
        let height = max(size.height * (1 - top - min(max(bottom, 0), 1)), 1)
        return CGRect(x: size.width * left, y: size.height * top, width: width, height: height)
    }
}
