import CoreGraphics
import Foundation
import Synchronization

extension StickerArt {
    public static func tileImage(of sticker: Sticker, side: Int) -> CGImage? {
        if let cached = tiles.withLock({ entries in entries.first { $0.sticker == sticker && $0.side == side }?.image }) {
            return cached
        }
        guard side > 0, let clear = CGContext.bitmap(width: side, height: side, format: .sRGB)?.makeImage(),
              let ctx = CGContext.bitmap(width: side, height: side, format: .sRGB) else {
            return nil
        }
        let full = CGFloat(side)
        let placed = full - Sticker.edgeBorder(side: full).width * 2
        var doc = EditorDocument(base: clear)
        guard let id = doc.addSticker(sticker, side: placed, centeredAt: CGPoint(x: full / 2, y: full / 2)),
              let index = doc.annotations.firstIndex(where: { $0.id == id }) else {
            return nil
        }
        doc.annotations[index].style.shadow = nil
        AnnotationRenderer.render(doc, into: ctx)
        guard let image = ctx.makeImage() else {
            return nil
        }
        tiles.withLock { entries in
            entries.append((sticker, side, image))
            if entries.count > maxTiles {
                entries.removeFirst(entries.count - maxTiles)
            }
        }
        return image
    }

    private static let maxTiles = 96
    private static let tiles = Mutex<[(sticker: Sticker, side: Int, image: CGImage)]>([])
}
