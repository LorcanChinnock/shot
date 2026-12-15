import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private func cutOut(_ rect: CGRect) -> Annotation {
    let side = Int(rect.width)
    let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    let radius = rect.width * 0.3
    ctx.fillEllipse(in: CGRect(x: rect.width / 2 - radius, y: rect.width / 2 - radius, width: radius * 2, height: radius * 2))
    return Annotation(kind: .image(AnnotationImage(ctx.makeImage()!), rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
}

private func opaque(_ rect: CGRect) -> Annotation {
    Annotation(kind: .image(AnnotationImage(solidImage(width: Int(rect.width), height: Int(rect.height))), rect: rect), color: RGBA(0, 0, 0), lineWidth: 0)
}

private func black(width: Int, height: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()!
}

private func palette(selecting annotation: Annotation, scale: CGFloat = 1) -> AnnotationPalette {
    AnnotationPalette(style: EditorStyle(), editingText: nil, editingTextIsNew: false, selection: annotation, tool: .select, scale: scale, imageLength: 300, sharedSpotlight: nil)
}

private func placedSticker(scale: CGFloat = 1) throws -> Annotation {
    var doc = EditorDocument(base: solidImage(width: 400, height: 300))
    let added = doc.addSticker(Sticker(.shot(.check)), side: 96, centeredAt: CGPoint(x: 200, y: 150), scale: scale)
    _ = try #require(added)
    return try #require(doc.annotations.last)
}

@Test func edgeIsOfferedForStickersAndImagesWithTransparency() throws {
    #expect(try placedSticker().offersEdge)
    #expect(cutOut(CGRect(x: 0, y: 0, width: 100, height: 100)).offersEdge)
    #expect(!opaque(CGRect(x: 0, y: 0, width: 100, height: 100)).offersEdge)
    #expect(!Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 10, y: 10)), color: RGBA(1, 0, 0), lineWidth: 4).offersEdge)
}

@Test func aTransparentImageShowsOnlyTheEdgeChip() {
    let state = cutOut(CGRect(x: 0, y: 0, width: 100, height: 100)).stickerStyle
    #expect(state == StickerStyleState(tint: nil, takesTint: false, edge: false, shadow: false, isSticker: false))
    #expect(opaque(CGRect(x: 0, y: 0, width: 100, height: 100)).stickerStyle == nil)
}

@Test func edgeOnAddsAWhiteOutlineSizedToTheImageAndASoftShadow() {
    let image = cutOut(CGRect(x: 0, y: 0, width: 120, height: 120))
    let style = image.styleWithEdge(true, scale: 2)
    #expect(style.border == Sticker.edgeBorder(side: 120))
    #expect(style.border?.kind == .outline)
    #expect(style.border?.color == RGBA(1, 1, 1))
    #expect(style.shadow == ShadowPreset.soft.shadow(scale: 2))
}

@Test func edgeOnKeepsAShadowSetElsewhere() {
    var image = cutOut(CGRect(x: 0, y: 0, width: 120, height: 120))
    let standard = ShadowPreset.standard.shadow(scale: 1)
    image.style = ObjectStyle(shadow: standard)
    #expect(image.styleWithEdge(true, scale: 1).shadow == standard)
}

@Test func edgeOffRemovesOnlyTheEdge() {
    var image = cutOut(CGRect(x: 0, y: 0, width: 120, height: 120))
    image.style = image.styleWithEdge(true, scale: 1)
    let off = image.styleWithEdge(false, scale: 1)
    #expect(off.border == nil)
    #expect(off.shadow == ShadowPreset.soft.shadow(scale: 1))
    image.style = ObjectStyle(border: Border(kind: .solid, lineWidth: 4, color: RGBA(1, 0, 0)))
    #expect(image.styleWithEdge(false, scale: 1) == image.style)
}

@Test func aStickersEdgeLeavesItsShadowChipAlone() throws {
    var sticker = try placedSticker()
    sticker.style = sticker.styleWithShadow(false, scale: 1)
    sticker.style = sticker.styleWithEdge(false, scale: 1)
    let back = sticker.styleWithEdge(true, scale: 1)
    #expect(back.border == Sticker.edgeBorder(side: 96))
    #expect(back.shadow == nil)
}

@Test func stickersStartWithEdgeAndOtherImagesWithout() throws {
    let sticker = try placedSticker(scale: 2)
    #expect(sticker.hasEdge)
    #expect(sticker.editorDefaultStyle(scale: 2) == Sticker.edgeStyle(side: 96, scale: 2))
    #expect(sticker.hasEditorDefaultStyle(scale: 2))
    let image = cutOut(CGRect(x: 0, y: 0, width: 100, height: 100))
    #expect(image.editorDefaultStyle(scale: 1)?.border == nil)
    #expect(image.editorDefaultStyle(scale: 1) == StyleKind.image.editorDefaultStyle)
}

@Test func resetStylePutsAStickersEdgeBack() throws {
    var sticker = try placedSticker(scale: 2)
    #expect(!palette(selecting: sticker, scale: 2).canReset)
    sticker.style = sticker.styleWithEdge(false, scale: 2)
    #expect(!sticker.hasEditorDefaultStyle(scale: 2))
    var changed = palette(selecting: sticker, scale: 2)
    #expect(changed.offersReset)
    #expect(changed.canReset)
    changed.reset()
    #expect(changed.selection?.style == Sticker.edgeStyle(side: 96, scale: 2))
}

@Test func resetStyleTakesAnImagesEdgeOff() {
    var image = cutOut(CGRect(x: 0, y: 0, width: 100, height: 100))
    #expect(!palette(selecting: image).canReset)
    image.style = image.styleWithEdge(true, scale: 1)
    var changed = palette(selecting: image)
    #expect(changed.canReset)
    changed.reset()
    #expect(changed.selection?.style.border == nil)
    #expect(changed.selection?.style.shadow == ShadowPreset.soft.shadow(scale: 1))
    #expect(!palette(selecting: opaque(CGRect(x: 0, y: 0, width: 100, height: 100))).offersReset)
}

@Test func theEdgeLooksTheSameOnTheCanvasAndInACopy() throws {
    var image = cutOut(CGRect(x: 100, y: 100, width: 100, height: 100))
    image.style = image.styleWithEdge(true, scale: 1)
    #expect(image.style.border?.lineWidth == 4)
    let doc = EditorDocument(base: black(width: 300, height: 300), annotations: [image])
    let copied = try #require(AnnotationRenderer.flatten(doc))
    let size = doc.exportSize
    let ctx = try #require(CGContext(
        data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    AnnotationRenderer.render(doc, into: ctx)
    let canvas = try #require(ctx.makeImage())
    for flat in [copied, canvas] {
        #expect(try pixel(flat, 150, 150) == [0, 0, 1, 1])
        #expect(try pixel(flat, 150 + 32, 150) == [1, 1, 1, 1])
        #expect(try pixel(flat, 150, 150 - 32) == [1, 1, 1, 1])
    }
    #expect(try pixel(copied, 150 + 32, 150) == pixel(canvas, 150 + 32, 150))
}
