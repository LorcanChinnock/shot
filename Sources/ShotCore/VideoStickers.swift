import CoreGraphics
import Foundation

extension AnimationPreset {
    public static let stickerDefault: AnimationPreset = .pop
}

extension Project {
    public func adding(sticker: Sticker, at start: Double, in frame: CGRect, scale: CGFloat) -> (project: Project, clip: UUID)? {
        let side = Sticker.placementSide(visible: frame.size, documentScale: scale)
        guard let annotation = Annotation.placing(sticker, side: side, centeredAt: CGPoint(x: frame.midX, y: frame.midY), scale: scale) else {
            return nil
        }
        let added = adding(annotation: annotation, at: start)
        return (added.project.applying(.stickerDefault, toClip: added.clip) ?? added.project, added.clip)
    }
}
