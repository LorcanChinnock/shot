import Foundation

public enum CropEditing {
    public enum Outcome: Equatable, Sendable {
        case nothing
        case cropImage(UUID, CGRect)
        case cropFrame(CGRect)
    }

    public static func toolBefore(taking previous: EditorTool) -> EditorTool {
        previous == .crop ? .select : previous
    }

    public static func startingDraft(imageBounds: CGRect?, frameCrop: CGRect?, contentRect: CGRect, holding aspect: CropAspect) -> CGRect {
        draft(imageBounds ?? frameCrop ?? contentRect, holding: aspect)
    }

    public static func outcome(draft: CGRect, image: (id: UUID, bounds: CGRect?)?, frameCrop: CGRect?, contentRect: CGRect, isFrameCropHidden: Bool) -> Outcome {
        if let image {
            guard let current = image.bounds, draft != current else {
                return .nothing
            }
            return .cropImage(image.id, draft)
        }
        guard draft.integral != (frameCrop ?? contentRect) || isFrameCropHidden else {
            return .nothing
        }
        return .cropFrame(draft)
    }

    public static func draft(_ draft: CGRect, holding aspect: CropAspect) -> CGRect {
        guard let ratio = aspect.ratio(for: draft.size) else {
            return draft
        }
        let fitted = CropGeometry.fit(ratio: ratio, in: draft)
        guard draft.width - fitted.width > 1 || draft.height - fitted.height > 1 else {
            return draft
        }
        return fitted
    }

    public static func canReset(draft: CGRect?, fullRect: CGRect?, contentRect: CGRect, hasFrameCrop: Bool) -> Bool {
        if let fullRect {
            return draft.map { $0 != fullRect } ?? false
        }
        return draft.map { $0 != contentRect } ?? hasFrameCrop
    }

    public static func resetDraft(fullRect: CGRect?, contentRect: CGRect) -> CGRect {
        fullRect ?? contentRect
    }
}
