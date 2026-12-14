import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

private let blue = RGBA(0, 0, 1)

private func arrow() -> Annotation {
    Annotation(kind: .arrow(from: CGPoint(x: 10, y: 30), to: CGPoint(x: 190, y: 30)), color: blue, lineWidth: 6)
}

private func palette(tool: EditorTool?, selection: Annotation? = nil, style: EditorStyle = EditorStyle(), scale: CGFloat = 2) -> AnnotationPalette {
    AnnotationPalette(
        style: style, editingText: nil, editingTextIsNew: false, selection: selection, tool: tool, scale: scale, imageLength: 200,
        sharedSpotlight: nil
    )
}

@Test func onlyTheMarksSharingTheMarkStyleTakeAGlow() {
    #expect(arrow().takesGlow)
    #expect(Annotation(kind: .line(from: .zero, to: CGPoint(x: 5, y: 5)), color: blue, lineWidth: 2).takesGlow)
    #expect(Annotation(kind: .shape(.rectangle, rect: CGRect(x: 0, y: 0, width: 10, height: 10)), color: blue, lineWidth: 2).takesGlow)
    #expect(Annotation(kind: .freehand([.zero, CGPoint(x: 4, y: 4)]), color: blue, lineWidth: 2).takesGlow)
    #expect(!Annotation(kind: .highlight(CGRect(x: 0, y: 0, width: 10, height: 10)), color: blue, lineWidth: 2).takesGlow)
    #expect(EditorTool.allCases.filter(\.takesGlow) == [.arrow, .line, .shape, .pen, .counter])
}

@Test func aGlowIsTheStylePanelsGlowShadow() {
    var mark = arrow()
    #expect(!mark.glows)
    mark.setGlow(true, scale: 2)
    #expect(mark.glows)
    #expect(mark.style.shadow == ShadowPreset.glow.shadow(scale: 2))
    mark.setGlow(false, scale: 2)
    #expect(mark.style.shadow == nil)
}

@Test func puttingTheGlowOutKeepsAnotherShadow() {
    var mark = arrow()
    mark.style.shadow = ShadowPreset.soft.shadow(scale: 1)
    #expect(!mark.glows)
    mark.setGlow(false, scale: 1)
    #expect(mark.style.shadow == ShadowPreset.soft.shadow(scale: 1))
}

@Test func aGlowSurvivesSavingAndOldMarksOpenWithout() throws {
    var mark = arrow()
    mark.setGlow(true, scale: 1)
    let decoded = try JSONDecoder().decode(Annotation.self, from: JSONEncoder().encode(mark))
    #expect(decoded.glows)
    #expect(decoded.style.shadow == mark.style.shadow)

    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(arrow())) as? [String: Any])
    json.removeValue(forKey: "objectStyle")
    let old = try JSONDecoder().decode(Annotation.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(!old.glows)
}

@Test func theStyleBarShowsGlowForMarksOnly() {
    #expect(palette(tool: .arrow).glow == false)
    #expect(palette(tool: .arrow).controls == [.width, .lineDash, .glow])
    #expect(palette(tool: .shape).controls == [.finish, .width, .outline, .glow])
    #expect(palette(tool: .pen).controls == [.width, .penLine, .glow])
    #expect(palette(tool: .highlight).glow == nil)
    #expect(palette(tool: .text).glow == nil)
}

@Test func switchingGlowOnLightsTheMarkJustDrawnAndTheNextOne() {
    var bar = palette(tool: .arrow, selection: arrow())
    bar.setGlow(true)
    #expect(bar.selection?.glows == true)
    #expect(bar.selection?.style.shadow == ShadowPreset.glow.shadow(scale: 2))
    #expect(bar.style.glow)
    #expect(bar.glow == true)
}

@Test func theSelectToolGlowsOnlyTheSelection() {
    var bar = palette(tool: .select, selection: arrow())
    bar.setGlow(true)
    #expect(bar.selection?.glows == true)
    #expect(!bar.style.glow)
}

@Test func resetStylePutsTheGlowOut() {
    var mark = arrow()
    mark.setGlow(true, scale: 2)
    var bar = palette(tool: .arrow, selection: mark, style: EditorStyle(glow: true))
    #expect(bar.canReset)
    bar.reset()
    #expect(bar.selection?.glows == false)
    #expect(!bar.style.glow)
}

@Test func pickingAGlowingLayerTurnsGlowOnForTheNextMark() {
    var mark = arrow()
    mark.setGlow(true, scale: 2)
    var bar = palette(tool: .arrow, selection: mark)
    bar.takeStyleOfSelection()
    #expect(bar.style.glow)
}

@Test func aDraftArrowAndPenStrokeGlowAndAHighlightDoesNot() throws {
    let glow = ShadowPreset.glow.shadow(scale: 1)
    let style = AnnotationDraft.Style(
        color: blue, fill: nil, noteColor: blue, lineWidth: 4, shape: .rectangle, redaction: .blur, redactionAmount: Redaction.defaultAmount,
        spotlight: SpotlightStyle(), alignment: .left, noteAlignment: .center, verticalAlignment: .middle, glow: glow
    )
    let drawn = try #require(AnnotationDraft.annotation(
        tool: .arrow, from: .zero, to: CGPoint(x: 50, y: 0), previous: nil, constrain: false, fromCenter: false, minDistance: 1, style: style
    ))
    #expect(drawn.style.shadow == glow)
    let stroke = try #require(AnnotationDraft.annotation(
        tool: .pen, from: .zero, to: CGPoint(x: 50, y: 0), previous: nil, constrain: false, fromCenter: false, minDistance: 1, style: style
    ))
    #expect(stroke.style.shadow == glow)
    let highlight = try #require(AnnotationDraft.annotation(
        tool: .highlight, from: .zero, to: CGPoint(x: 50, y: 20), previous: nil, constrain: false, fromCenter: false, minDistance: 1, style: style
    ))
    #expect(highlight.style.shadow == nil)
}

private func blueBelowTheStroke(of mark: Annotation) throws -> UInt8 {
    let doc = EditorDocument(base: solidImage(width: 200, height: 60), annotations: [mark])
    let image = try #require(AnnotationRenderer.flatten(doc))
    return try pixelBytes(image, 100, 39)[2]
}

@Test func aGlowingMarkPaintsItsColourOutsideTheStroke() throws {
    var glowing = arrow()
    glowing.setGlow(true, scale: 1)
    #expect(try blueBelowTheStroke(of: arrow()) == 0)
    #expect(try blueBelowTheStroke(of: glowing) > 10)
}

@Test func theSwitchAndTheStylePanelShareOneGlow() {
    var style = EditorStyle(objectStyles: [.mark: ObjectStyle(shadow: ShadowPreset.glow.shadow(scale: 1))])
    #expect(style.glow)
    #expect(palette(tool: .arrow, style: style).glow == true)
    style.glow = false
    #expect(style.objectStyles[.mark] == nil)
    #expect(style.editorObjectStyle(for: .mark, scale: 1).shadow == nil)
    style.glow = true
    #expect(style.objectStyles[.mark]?.shadow == ShadowPreset.glow.shadow(scale: 1))
}

@Test func turningTheGlowOffKeepsAMarksBorder() {
    let border = ObjectStyle(shadow: ShadowPreset.glow.shadow(scale: 1), border: Border(kind: .outline, lineWidth: 2, color: RGBA(0, 0, 0)))
    var style = EditorStyle(objectStyles: [.mark: border])
    style.glow = false
    #expect(style.objectStyles[.mark]?.shadow == nil)
    #expect(style.objectStyles[.mark]?.border == border.border)
}

@Test func aTunedGlowIsStillTheGlowNewMarksStartWith() {
    let tuned = Shadow(elevation: 18, opacity: 0.6, tint: .object, isOffset: false)
    let style = EditorStyle(objectStyles: [.mark: ObjectStyle(shadow: tuned)])
    #expect(style.glow)
    #expect(style.editorObjectStyle(for: .mark, scale: 2).shadow == ObjectStyle(shadow: tuned).scaled(by: 2).shadow)
    #expect(style.objectStyle(for: .mark, scale: 2).shadow == ObjectStyle(shadow: tuned).scaled(by: 2).shadow)
}
