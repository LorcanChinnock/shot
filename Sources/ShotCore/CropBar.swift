import CoreGraphics
import Foundation

public enum CropBar {
    public static func keptSize(draft: CGRect, croppingImage: Bool, contentRect: CGRect) -> CGSize {
        if croppingImage {
            return draft.size
        }
        let kept = draft.integral.intersection(contentRect)
        return kept.isNull ? .zero : kept.size
    }

    public static func origin(bar: CGSize, in canvas: CGSize, foot: CGSize, inset: CGFloat = 16) -> CGPoint {
        let bottom = canvas.height - inset - bar.height
        let clear = inset + foot.width + gap
        let centred = ((canvas.width - bar.width) / 2).rounded()
        if centred >= clear {
            return CGPoint(x: centred, y: bottom)
        }
        let right = canvas.width - inset - bar.width
        if right >= clear {
            return CGPoint(x: right, y: bottom)
        }
        return CGPoint(x: max(inset, centred), y: canvas.height - inset - foot.height - gap - bar.height)
    }

    public static let gap: CGFloat = 8

    public static func clearance(origin: CGPoint, in canvas: CGSize) -> CGFloat {
        max(0, canvas.height - origin.y)
    }
}

extension CropBar {
    public static func keptSize(videoDraft draft: CGRect, croppingFrame: Bool, canvas: CGSize) -> CGSize {
        croppingFrame ? VideoFrameCrop.outputRect(crop: draft, canvas: canvas).size : draft.standardized.size
    }
}

public enum CropMarks {
    public static let thickness: CGFloat = 4
    public static let length: CGFloat = 18
    public static let outset: CGFloat = 3
    public static let barLength: CGFloat = 26
    public static let barWidth: CGFloat = 5
    public static let barRadius: CGFloat = 2.5
    private static let barOutset: CGFloat = 4

    public static func corners(of crop: CGRect) -> [[CGPoint]] {
        [(crop.minX, crop.minY), (crop.maxX, crop.minY), (crop.minX, crop.maxY), (crop.maxX, crop.maxY)].map { x, y in
            let sx: CGFloat = x == crop.minX ? 1 : -1
            let sy: CGFloat = y == crop.minY ? 1 : -1
            let cx = x - sx * outset, cy = y - sy * outset
            return [
                CGPoint(x: cx, y: cy),
                CGPoint(x: cx + sx * length, y: cy),
                CGPoint(x: cx + sx * length, y: cy + sy * thickness),
                CGPoint(x: cx + sx * thickness, y: cy + sy * thickness),
                CGPoint(x: cx + sx * thickness, y: cy + sy * length),
                CGPoint(x: cx, y: cy + sy * length),
            ]
        }
    }

    public static func bars(of crop: CGRect) -> [CGRect] {
        let room = barLength + length * 2
        var bars: [CGRect] = []
        if crop.width > room {
            bars.append(CGRect(x: crop.midX - barLength / 2, y: crop.minY - barOutset, width: barLength, height: barWidth))
            bars.append(CGRect(x: crop.midX - barLength / 2, y: crop.maxY - (barWidth - barOutset), width: barLength, height: barWidth))
        }
        if crop.height > room {
            bars.append(CGRect(x: crop.minX - barOutset, y: crop.midY - barLength / 2, width: barWidth, height: barLength))
            bars.append(CGRect(x: crop.maxX - (barWidth - barOutset), y: crop.midY - barLength / 2, width: barWidth, height: barLength))
        }
        return bars
    }
}
