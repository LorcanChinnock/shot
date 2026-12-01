import CoreGraphics
import Foundation

public enum VideoCropTarget: Equatable, Sendable {
    case frame
    case clip(UUID)
}

extension Project {
    public func showing(cropping target: VideoCropTarget?) -> Project {
        switch target {
        case nil: self
        case .frame: setting(frameCrop: nil)
        case let .clip(id): setting(crop: nil, of: id) ?? self
        }
    }

    public func cropBounds(of target: VideoCropTarget?) -> CGRect? {
        switch target {
        case nil: nil
        case .frame: CGRect(origin: .zero, size: canvasSize)
        case let .clip(id): clip(id).map { CGRect(origin: .zero, size: $0.size) }
        }
    }

    public func applying(cropDraft draft: CGRect, bounds: CGRect, to target: VideoCropTarget) -> Project? {
        switch target {
        case .frame:
            setting(frameCrop: draft)
        case let .clip(id):
            setting(crop: ImageCrop(visible: draft, within: bounds), of: id)
        }
    }

    public func keepingSelection(clip: UUID?, keyframe: Double?) -> (clip: UUID?, keyframe: Double?) {
        let kept = clip.flatMap { self.clip($0) != nil || annotationClip($0) != nil ? $0 : nil }
        let animation = kept.flatMap(self.animation(ofClip:))
        let keptKeyframe = keyframe.flatMap { time in
            AnimatedProperty.allCases.contains { animation?.hasKeyframe($0, at: time) == true } ? time : nil
        }
        return (kept, keptKeyframe)
    }
}

public enum TimelineSelection {
    public static func clamped(_ time: Double, to duration: Double) -> Double {
        min(max(time, 0), duration)
    }

    public static func range(from anchor: Double, to time: Double, duration: Double) -> (range: Range<Double>?, shownTime: Double) {
        let ends = (clamped(anchor, to: duration), clamped(time, to: duration))
        return (ends.0 == ends.1 ? nil : min(ends.0, ends.1)..<max(ends.0, ends.1), ends.1)
    }
}
