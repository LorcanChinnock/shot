import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let yellow = RGBA.presets[2]
private let bubble = CGRect(x: 100, y: 100, width: 200, height: 100)

private func callout(_ string: String = "Wrong balance", id: UUID = UUID(), rect: CGRect = bubble, tip: CGPoint?, color: RGBA = yellow) -> Annotation {
    var note = Annotation(id: id, kind: .note(string, rect: rect), color: color, lineWidth: 4)
    note.pointerTip = tip
    return note
}

private func close(_ a: CGRect, _ b: CGRect, within slack: CGFloat = 0.01) -> Bool {
    abs(a.minX - b.minX) <= slack && abs(a.minY - b.minY) <= slack && abs(a.maxX - b.maxX) <= slack && abs(a.maxY - b.maxY) <= slack
}

private func frame(_ annotation: Annotation) throws -> CGRect {
    try #require(annotation.noteLayout).frame
}

private func rounded(_ rect: CGRect, radius: CGFloat = 10) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

@Test func theTailGrowsFromInsideTheBubbleTowardsTheTip() throws {
    for tip in [CGPoint(x: 40, y: 150), CGPoint(x: 380, y: 160), CGPoint(x: 180, y: 20), CGPoint(x: 220, y: 290), CGPoint(x: 20, y: 20)] {
        let tail = try #require(CalloutPointer.tail(bubble: bubble, cornerRadius: 10, tip: tip, preferredHalfWidth: 14), "\(tip)")
        #expect(tail.tip == tip)
        #expect(rounded(bubble).contains(tail.baseStart) && rounded(bubble).contains(tail.baseEnd), "\(tip)")
        let toTip = CGVector(dx: tip.x - bubble.midX, dy: tip.y - bubble.midY)
        let toBase = CGVector(dx: tail.baseCentre.x - bubble.midX, dy: tail.baseCentre.y - bubble.midY)
        #expect(abs(toTip.dx * toBase.dy - toTip.dy * toBase.dx) < 0.01, "\(tip)")
        #expect(toTip.dx * toBase.dx + toTip.dy * toBase.dy >= 0, "\(tip)")
    }
}

@Test func aTipInsideTheBubbleHasNoPointer() {
    #expect(CalloutPointer.tail(bubble: bubble, cornerRadius: 10, tip: CGPoint(x: 150, y: 120), preferredHalfWidth: 14) == nil)
    let inside = CalloutPointer.outline(bubble: bubble, cornerRadius: 10, tip: CGPoint(x: 150, y: 120), preferredHalfWidth: 14)
    let plain = CalloutPointer.outline(bubble: bubble, cornerRadius: 10, tip: nil, preferredHalfWidth: 14)
    #expect(close(inside.boundingBoxOfPath, plain.boundingBoxOfPath))
    #expect(close(plain.boundingBoxOfPath, bubble))
}

@Test func theTailHasItsFullWidthWhereItLeavesTheBubble() throws {
    let tip = CGPoint(x: 200, y: 320)
    let tail = try #require(CalloutPointer.tail(bubble: bubble, cornerRadius: 10, tip: tip, preferredHalfWidth: 14))
    #expect(abs(tail.baseWidth - 28) < 0.001)
    #expect(abs(tail.baseCentre.x - tip.x) < 0.001)
    #expect(tail.baseCentre.y < bubble.maxY)
}

@Test func theTailMovesSmoothlyAsTheTipCirclesTheBubble() throws {
    let centre = CGPoint(x: bubble.midX, y: bubble.midY)
    for distance: CGFloat in [80, 150, 400] {
        var previous: CalloutPointer.Tail?
        for step in 0...720 {
            let angle = CGFloat(step) * .pi / 360
            let tip = CGPoint(x: centre.x + cos(angle) * distance * 2, y: centre.y + sin(angle) * distance)
            let tail = try #require(CalloutPointer.tail(bubble: bubble, cornerRadius: 10, tip: tip, preferredHalfWidth: 14), "\(distance) \(step)")
            #expect(rounded(bubble).contains(tail.baseStart) && rounded(bubble).contains(tail.baseEnd), "\(distance) \(step)")
            if let previous {
                #expect(hypot(tail.baseStart.x - previous.baseStart.x, tail.baseStart.y - previous.baseStart.y) < 3, "\(distance) \(step)")
                #expect(hypot(tail.baseEnd.x - previous.baseEnd.x, tail.baseEnd.y - previous.baseEnd.y) < 3, "\(distance) \(step)")
            }
            previous = tail
        }
    }
}

@Test func aSmallBubbleKeepsItsTailInside() throws {
    let small = CGRect(x: 0, y: 0, width: 20, height: 12)
    let tail = try #require(CalloutPointer.tail(bubble: small, cornerRadius: 10, tip: CGPoint(x: 40, y: 40), preferredHalfWidth: 14))
    #expect(rounded(small, radius: 6).contains(tail.baseStart) && rounded(small, radius: 6).contains(tail.baseEnd))
}

@Test func theOutlineIsOneShapeThatReachesTheTip() {
    let tip = CGPoint(x: 200, y: 320)
    let outline = CalloutPointer.outline(bubble: bubble, cornerRadius: 10, tip: tip, preferredHalfWidth: 14)
    #expect(outline.boundingBoxOfPath.maxY >= 319.9)
    #expect(abs(outline.boundingBoxOfPath.minY - bubble.minY) < 0.01)
    #expect(outline.contains(CGPoint(x: 200, y: 250)))
    #expect(outline.contains(CGPoint(x: 200, y: 150)))
    #expect(!outline.contains(CGPoint(x: 260, y: 250)))
}

@Test func onlyNotesKeepAPointerTip() {
    var arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 10, y: 10)), color: yellow, lineWidth: 4)
    arrow.pointerTip = CGPoint(x: 5, y: 5)
    #expect(arrow.pointerTip == nil)
    #expect(!arrow.isCallout)
    #expect(callout(tip: CGPoint(x: 0, y: 0)).isCallout)
    #expect(!callout(tip: nil).isCallout)
}

@Test func clickingThePointerSelectsTheCallout() {
    let tip = CGPoint(x: 200, y: 320)
    let pointing = callout(tip: tip)
    let plain = callout(tip: nil)
    let onPointer = CGPoint(x: 200, y: 280)
    #expect(pointing.hitTest(onPointer, tolerance: 0))
    #expect(!plain.hitTest(onPointer, tolerance: 0))
    #expect(pointing.hitTest(CGPoint(x: 200, y: 323), tolerance: 4))
    #expect(!pointing.hitTest(CGPoint(x: 280, y: 290), tolerance: 4))
}

@Test func thePointerCountsTowardsThePaintedSize() throws {
    let tip = CGPoint(x: 40, y: 400)
    let pointing = callout(tip: tip)
    let plain = callout(tip: nil)
    #expect(pointing.bounds == plain.bounds)
    #expect(pointing.paintedBounds.insetBy(dx: -0.01, dy: -0.01).contains(try frame(pointing)))
    #expect(pointing.paintedBounds.minX <= tip.x + 0.01)
    #expect(pointing.paintedBounds.maxY >= tip.y - 0.01)
    #expect(pointing.drawnArea().contains(tip))
}

@Test func movingTheMarkMovesTheTipButMovingTheBubbleLeavesIt() throws {
    let tip = CGPoint(x: 200, y: 320)
    var moved = callout(tip: tip)
    moved.offset(by: CGVector(dx: 30, dy: -10))
    #expect(moved.pointerTip == CGPoint(x: 230, y: 310))
    #expect(try frame(moved).origin == CGPoint(x: 130, y: 90))

    var bubbleOnly = callout(tip: tip)
    bubbleOnly.moveBubble(by: CGVector(dx: 30, dy: -10))
    #expect(bubbleOnly.pointerTip == tip)
    #expect(try frame(bubbleOnly).origin == CGPoint(x: 130, y: 90))
}

@Test func scalingTheMarkScalesTheTipAboutItsCentre() throws {
    let original = callout(tip: CGPoint(x: 200, y: 300))
    let centre = CGPoint(x: original.bounds.midX, y: original.bounds.midY)
    let scaled = original.scaled(by: 2)
    let tip = try #require(scaled.pointerTip)
    #expect(abs(tip.x - (centre.x + (200 - centre.x) * 2)) < 0.001)
    #expect(abs(tip.y - (centre.y + (300 - centre.y) * 2)) < 0.001)
}

@Test func aCalloutSavesItsTipAndOpensAgain() throws {
    let saved = callout(tip: CGPoint(x: 40, y: 400))
    let data = try JSONEncoder().encode(saved)
    #expect(try JSONDecoder().decode(Annotation.self, from: data) == saved)
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["pointerTip"] != nil)
}

@Test func aNoteWithoutATipSavesNoPointerKey() throws {
    let data = try JSONEncoder().encode(callout(tip: nil))
    let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["pointerTip"] == nil)
}

@Test func aCalloutReadWithoutItsTipIsAPlainNote() throws {
    let saved = callout(tip: CGPoint(x: 40, y: 400))
    var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
    object.removeValue(forKey: "pointerTip")
    let opened = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(opened == callout(id: saved.id, tip: nil))
}

@Test func aBrokenTipOpensAsAPlainNote() throws {
    let saved = callout(tip: CGPoint(x: 40, y: 400))
    var object = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
    object["pointerTip"] = "not a point"
    let opened = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(opened.pointerTip == nil)
    #expect(opened.text == "Wrong balance")
}

@Test func aCalloutIsNamedCalloutAndItsText() {
    #expect(callout(tip: CGPoint(x: 0, y: 0)).layerName == "Callout Wrong balance")
    #expect(callout("", tip: CGPoint(x: 0, y: 0)).layerName == "Callout")
    #expect(callout(tip: CGPoint(x: 0, y: 0)).kindTitle == "Callout")
    #expect(callout(tip: nil).layerName == "Wrong balance")
    #expect(callout(tip: nil).kindTitle == "Note")
    #expect(callout(tip: CGPoint(x: 0, y: 0)).layerSymbol != callout(tip: nil).layerSymbol)
}

@Test func transparentPaperOutlinesTheCalloutInTheTextColour() throws {
    let clear = callout(tip: CGPoint(x: 200, y: 320), color: RGBA(1, 1, 1, 0))
    let layout = try #require(clear.noteLayout)
    #expect(clear.calloutStroke(layout)?.color == layout.ink)
    let paper = callout(tip: CGPoint(x: 200, y: 320))
    #expect(paper.calloutStroke(try #require(paper.noteLayout)) == nil)
    let plainClear = callout(tip: nil, color: RGBA(1, 1, 1, 0))
    #expect(plainClear.calloutStroke(try #require(plainClear.noteLayout)) == nil)
}

@Test func aCalloutIsASolidBubbleAndAStickyNoteStaysPale() throws {
    let red = RGBA.presets[0]
    let bubbleLayout = try #require(callout(tip: CGPoint(x: 200, y: 320), color: red).noteLayout)
    let paperLayout = try #require(callout(tip: nil, color: red).noteLayout)
    #expect(bubbleLayout.fill == red && bubbleLayout.isBubble)
    #expect(bubbleLayout.ink == red.contrastingInk)
    let blackLayout = try #require(callout(tip: CGPoint(x: 200, y: 320), color: RGBA.presets[5]).noteLayout)
    #expect(blackLayout.ink == RGBA(1, 1, 1))
    #expect(paperLayout.fill == red.noteFill && !paperLayout.isBubble)
    #expect(bubbleLayout.cornerRadius > paperLayout.cornerRadius)
}

@Test func anOutlinedCalloutStrokesItsOutlineColour() throws {
    var outlined = callout(tip: CGPoint(x: 200, y: 320))
    outlined.calloutOutline = RGBA.presets[5]
    let layout = try #require(outlined.noteLayout)
    let stroke = try #require(outlined.calloutStroke(layout))
    #expect(stroke.color == RGBA.presets[5])
    #expect(stroke.width >= 1)
    outlined.calloutOutline = .clear
    #expect(outlined.calloutOutline == nil)
    var arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 10, y: 10)), color: yellow, lineWidth: 4)
    arrow.calloutOutline = RGBA.presets[5]
    #expect(arrow.calloutOutline == nil)
}

@Test func aCalloutSavesItsOutlineAndOpensWithoutABrokenOne() throws {
    var saved = callout(tip: CGPoint(x: 40, y: 400))
    saved.calloutOutline = RGBA.presets[4]
    let data = try JSONEncoder().encode(saved)
    #expect(try JSONDecoder().decode(Annotation.self, from: data) == saved)
    var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    object["calloutOutline"] = "not a colour"
    let opened = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(opened.calloutOutline == nil)
    #expect(opened.pointerTip == saved.pointerTip)
    let plain = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(callout(tip: CGPoint(x: 40, y: 400)))) as? [String: Any])
    #expect(plain["calloutOutline"] == nil)
}

@Test func theNextCalloutTakesTheOutlineYouPicked() throws {
    var palette = AnnotationPalette(
        style: EditorStyle(tool: .callout), editingText: nil, editingTextIsNew: false, selection: nil, tool: .callout, scale: 1, imageLength: 1000, sharedSpotlight: nil
    )
    #expect(palette.offersCalloutOutline && palette.calloutOutline == nil)
    palette.setCalloutOutline(RGBA.presets[5])
    #expect(palette.style.calloutOutline == RGBA.presets[5])
    var style = draftStyle
    style.calloutOutline = palette.style.calloutOutline
    #expect(AnnotationDraft.callout(id: UUID(), pointingAt: .zero, bubbleAt: CGPoint(x: 300, y: 300), style: style).calloutOutline == RGBA.presets[5])
    palette.reset()
    #expect(palette.style.calloutOutline == nil)
    let sticky = AnnotationPalette(
        style: EditorStyle(tool: .note), editingText: nil, editingTextIsNew: false, selection: nil, tool: .note, scale: 1, imageLength: 1000, sharedSpotlight: nil
    )
    #expect(!sticky.offersCalloutOutline && !sticky.controls.contains(.calloutOutline))
}

@Test func outliningASelectedCalloutChangesOnlyThatCallout() throws {
    let picked = callout(tip: CGPoint(x: 40, y: 400))
    var palette = AnnotationPalette(
        style: EditorStyle(tool: .select), editingText: nil, editingTextIsNew: false, selection: picked, tool: .select, scale: 1, imageLength: 1000, sharedSpotlight: nil
    )
    #expect(palette.controls.contains(.calloutOutline))
    #expect(palette.colorRow == .bubble)
    palette.setCalloutOutline(RGBA.presets[0])
    #expect(palette.selection?.calloutOutline == RGBA.presets[0])
    #expect(palette.style.calloutOutline == nil)
}

private func black(_ side: Int) throws -> CGImage {
    let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let ctx = try #require(CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
    return try #require(ctx.makeImage())
}

@Test func aCalloutRendersItsPointerInThePaperColour() throws {
    let plain = Annotation(kind: .note("Hi", rect: CGRect(x: 20, y: 20, width: 120, height: 60)), color: yellow, lineWidth: 2)
    var pointing = plain
    pointing.pointerTip = CGPoint(x: 80, y: 190)
    let base = try black(200)
    let withPointer = try #require(AnnotationRenderer.flatten(EditorDocument(base: base, annotations: [pointing])))
    let without = try #require(AnnotationRenderer.flatten(EditorDocument(base: base, annotations: [plain])))
    #expect(try pixel(withPointer, 80, 120)[0] > 0.8)
    #expect(try pixel(without, 80, 120)[0] < 0.2)
    #expect(try pixel(withPointer, 140, 120)[0] < 0.2)
}

private let draftStyle = AnnotationDraft.Style(
    color: RGBA.presets[0], fill: nil, noteColor: RGBA.presets[2], lineWidth: 4, shape: .rectangle, redaction: .blur, redactionAmount: 0.01,
    spotlight: SpotlightStyle(), alignment: .left, noteAlignment: .center, verticalAlignment: .middle
)

private func drafted(from tip: CGPoint, to point: CGPoint, in canvas: CGRect? = nil) -> Annotation {
    AnnotationDraft.callout(id: UUID(), pointingAt: tip, bubbleAt: point, clickPlacesIn: canvas, style: draftStyle)
}

@Test func draggingOutACalloutPointsAtWhereYouPressed() throws {
    let tip = CGPoint(x: 100, y: 400), end = CGPoint(x: 400, y: 100)
    let callout = drafted(from: tip, to: end)
    #expect(callout.pointerTip == tip)
    #expect(abs(callout.bounds.midX - end.x) < 0.001 && abs(callout.bounds.midY - end.y) < 0.001)
    #expect(callout.color == RGBA.presets[2])
    #expect(callout.boundsWithPointer.contains(CGPoint(x: 101, y: 399)))
    #expect(callout.alignment == .center && callout.verticalAlignment == .middle)
    let draft = try #require(AnnotationDraft.annotation(
        tool: .callout, from: tip, to: end, previous: callout, constrain: false, fromCenter: false, minDistance: 1, style: draftStyle
    ))
    #expect(draft == callout)
}

@Test func aClickPlacesACalloutWithAShortPointerInsideTheCanvas() {
    let canvas = CGRect(x: 0, y: 0, width: 1000, height: 600)
    for tip in [CGPoint(x: 500, y: 300), CGPoint(x: 500, y: 2), CGPoint(x: 3, y: 300), CGPoint(x: 998, y: 598)] {
        let callout = drafted(from: tip, to: tip, in: canvas)
        #expect(callout.pointerTip == tip)
        #expect(!callout.bounds.contains(tip), "\(tip)")
        #expect(canvas.contains(callout.bounds), "\(tip)")
        #expect(abs(callout.bounds.midY - tip.y) < callout.noteFontSize * 4, "\(tip)")
    }
}

@Test func aClickedCalloutGrowsAwayFromWhatItPointsAt() {
    let tip = CGPoint(x: 500, y: 300)
    var callout = drafted(from: tip, to: tip, in: CGRect(x: 0, y: 0, width: 1000, height: 600))
    callout.setText("A longer note that wraps over quite a few lines as you type it in")
    #expect(callout.bounds.minY > tip.y)
}

@Test func theTipHandleAimsTheCalloutAndLeavesTheBubble() throws {
    var callout = drafted(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 400, y: 100))
    #expect(callout.handles.last?.handle == .tip)
    #expect(callout.handle(at: CGPoint(x: 101, y: 399), tolerance: 6) == .tip)
    let bubble = callout.bounds
    callout.resize(.tip, to: CGPoint(x: 700, y: 300))
    #expect(callout.pointerTip == CGPoint(x: 700, y: 300))
    #expect(callout.bounds == bubble)
    let inside = CGPoint(x: bubble.midX, y: bubble.midY)
    callout.resize(.tip, to: inside)
    #expect(callout.handle(at: inside, tolerance: 6) == .tip)
    var note = callout
    note.pointerTip = nil
    note.resize(.tip, to: .zero)
    #expect(note.pointerTip == nil)
    #expect(!note.handles.contains { $0.handle == .tip })
}

@Test func draggingACalloutKeepsItsTipAndNudgingMovesBoth() throws {
    let callout = drafted(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 400, y: 100))
    let base = try #require(CGContext(data: nil, width: 800, height: 600, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage())
    let delta = CGVector(dx: 20, dy: 30)
    var dragged = EditorDocument(base: base, annotations: [callout])
    dragged.drag(callout.id, by: delta, margin: 0)
    #expect(dragged.annotations[0].pointerTip == callout.pointerTip)
    #expect(dragged.annotations[0].bounds == callout.bounds.offsetBy(dx: 20, dy: 30))
    var nudged = EditorDocument(base: base, annotations: [callout])
    nudged.move(callout.id, by: delta, margin: 0)
    #expect(nudged.annotations[0].pointerTip == CGPoint(x: 120, y: 430))
}

@Test func theCalloutToolSitsAfterStickyNoteAndOffersItsStyles() throws {
    let tools = EditorToolbarLayout.drawingTools
    let note = try #require(tools.firstIndex(of: .note))
    #expect(tools[note + 1] == .callout)
    #expect(EditorTool(key: "k") == .callout)
    #expect(EditorTool.picking([drafted(from: .zero, to: CGPoint(x: 400, y: 100))]) == .callout)
    func palette(_ tool: EditorTool) -> AnnotationPalette {
        AnnotationPalette(style: EditorStyle(tool: tool), editingText: nil, editingTextIsNew: false, selection: nil, tool: tool, scale: 2, imageLength: 1000, sharedSpotlight: nil)
    }
    let callout = palette(.callout), sticky = palette(.note)
    #expect(callout.colorRow == .bubble && sticky.colorRow == .paper)
    #expect(callout.controls == sticky.controls.flatMap { $0 == .width ? [$0, .calloutOutline] : [$0] })
    #expect(callout.color == sticky.color && callout.shownSize == sticky.shownSize && callout.customSlot == sticky.customSlot)
}

@Test func aShortDragPutsTheBubbleOnTheSideYouDraggedTo() {
    let tip = CGPoint(x: 500, y: 300)
    let sides: [(CGVector, (CGRect) -> Bool)] = [
        (CGVector(dx: 60, dy: 4), { $0.minX > tip.x }), (CGVector(dx: -60, dy: 4), { $0.maxX < tip.x }),
        (CGVector(dx: 5, dy: 25), { $0.minY > tip.y }), (CGVector(dx: 5, dy: -25), { $0.maxY < tip.y }),
    ]
    for (drag, isOnThatSide) in sides {
        let callout = drafted(from: tip, to: CGPoint(x: tip.x + drag.dx, y: tip.y + drag.dy))
        #expect(isOnThatSide(callout.bounds), "\(drag)")
        let gap = max(callout.bounds.minX - tip.x, tip.x - callout.bounds.maxX, callout.bounds.minY - tip.y, tip.y - callout.bounds.maxY)
        #expect(gap >= callout.noteFontSize, "\(drag)")
    }
}

@Test func theCanvasGrowsForATipDraggedPastItsEdge() throws {
    let callout = drafted(from: CGPoint(x: 100, y: 400), to: CGPoint(x: 400, y: 100))
    let base = try #require(CGContext(data: nil, width: 800, height: 600, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage())
    var doc = EditorDocument(base: base, annotations: [callout])
    doc.annotations[0].resize(.tip, to: CGPoint(x: -80, y: 300))
    doc.grow(toFit: doc.annotations[0], margin: 10)
    #expect(doc.contentRect.minX <= -80)
    doc.annotations[0].resize(.tip, to: CGPoint(x: 100, y: 300))
    doc.shrinkPadding(margin: 10)
    #expect(doc.contentRect.minX == 0)
}

@Test func draggingACalloutMovesTheBubbleSmoothly() {
    let tip = CGPoint(x: 500, y: 300)
    func centre(angle: CGFloat, distance: CGFloat) -> CGPoint {
        let bounds = drafted(from: tip, to: CGPoint(x: tip.x + cos(angle) * distance, y: tip.y + sin(angle) * distance)).bounds
        return CGPoint(x: bounds.midX, y: bounds.midY)
    }
    for distance: CGFloat in [2, 20, 60, 300] {
        var previous = centre(angle: 0, distance: distance)
        for step in 1...720 {
            let next = centre(angle: CGFloat(step) * .pi / 360, distance: distance)
            #expect(hypot(next.x - previous.x, next.y - previous.y) < 6, "\(distance) \(step)")
            previous = next
        }
    }
    for angle: CGFloat in [0, 0.4, .pi / 2, 2.5, 4] {
        var previous = centre(angle: angle, distance: 1)
        for distance in stride(from: CGFloat(2), through: 400, by: 2) {
            let next = centre(angle: angle, distance: distance)
            #expect(hypot(next.x - previous.x, next.y - previous.y) < 4, "\(angle) \(distance)")
            previous = next
        }
    }
}

@Test func clickingTheTextEditsItAndClickingTheRestSelects() throws {
    var note = callout("Hi", tip: CGPoint(x: 200, y: 320))
    note.alignment = .center
    note.verticalAlignment = .middle
    let layout = try #require(note.noteLayout)
    let area = try #require(note.noteTextArea)
    #expect(area.width < layout.frame.width / 2)
    #expect(note.clickEditsText(at: CGPoint(x: area.midX, y: area.midY)))
    #expect(!note.clickEditsText(at: CGPoint(x: layout.frame.minX + 2, y: layout.frame.midY)))
    #expect(!note.clickEditsText(at: CGPoint(x: layout.frame.midX, y: layout.frame.minY + 2)))
    #expect(!note.clickEditsText(at: CGPoint(x: 200, y: 300)))

    let empty = callout("", tip: nil)
    let emptyFrame = try frame(empty)
    let emptyArea = try #require(empty.noteTextArea)
    #expect(empty.clickEditsText(at: CGPoint(x: emptyArea.midX, y: emptyArea.midY)))
    #expect(!empty.clickEditsText(at: CGPoint(x: emptyFrame.minX + 1, y: emptyArea.midY)))
    #expect(emptyFrame.contains(emptyArea))
}
