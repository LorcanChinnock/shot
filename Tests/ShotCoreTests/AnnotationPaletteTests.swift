import Foundation
import Testing
@testable import ShotCore

private let red = RGBA(1, 0, 0)
private let blue = RGBA(0, 0, 1)
private let arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 100, y: 0)), color: red, lineWidth: 8)
private let box = Annotation(kind: .shape(.rectangle, rect: CGRect(x: 0, y: 0, width: 50, height: 50)), color: red, lineWidth: 4)
private let note = Annotation(kind: .note("Hi", rect: CGRect(x: 0, y: 0, width: 80, height: 40)), color: RGBA.presets[2], lineWidth: 4)

private func palette(tool: EditorTool? = .arrow, selection: Annotation? = nil, editing: Annotation? = nil, isNew: Bool = false, scale: CGFloat = 2) -> AnnotationPalette {
    AnnotationPalette(style: EditorStyle(tool: tool ?? .arrow), editingText: editing, editingTextIsNew: isNew, selection: selection, tool: tool, scale: scale, imageLength: 1000, sharedSpotlight: nil)
}

@Test func eachToolAndSelectionUsesItsColourSlot() {
    #expect(palette(tool: .note).customSlot == .note)
    #expect(palette(tool: .highlight).customSlot == .highlight)
    #expect(palette(tool: .pen).customSlot == .stroke)
    #expect(palette(tool: nil).customSlot == .stroke)
    #expect(palette(tool: .highlight, selection: arrow).customSlot == .stroke)
    #expect(palette(tool: .arrow, editing: note).customSlot == .note)
    #expect(palette(tool: .shape).customSlot == .stroke)

    var picked = palette(tool: .note)
    picked.pickCustom(blue)
    #expect(picked.style.customColors == [.note: blue])
    #expect(picked.style.noteColor == blue)
    #expect(picked.lastCustom == blue)
}

@Test func theToolbarStylesTheNextAnnotationUnlessOnePickedWithSelectIsSelected() {
    var idle = palette(tool: .arrow)
    idle.setColor(blue)
    #expect(idle.style.color == blue)
    #expect(idle.selection == nil)

    var drawn = palette(tool: .arrow, selection: arrow)
    drawn.setColor(blue)
    #expect(drawn.selection?.color == blue)
    #expect(drawn.style.color == blue)

    var picked = palette(tool: .select, selection: arrow)
    picked.setColor(blue)
    picked.setLineWidth(points: 2)
    #expect(picked.selection?.color == blue)
    #expect(picked.selection?.lineWidth == 4)
    #expect(picked.style == EditorStyle(tool: .select))

    var highlighter = palette(tool: .highlight)
    highlighter.setColor(blue)
    #expect(highlighter.style.highlightColor == blue)
    #expect(highlighter.style.color == EditorStyle().color)
}

@Test func textBeingTypedTakesTheStyleAndANewOneAlsoSetsTheNext() {
    var existing = palette(tool: .select, selection: arrow, editing: note)
    existing.setColor(blue)
    existing.setAlignment(.right)
    #expect(existing.editingText?.color == blue)
    #expect(existing.editingText?.alignment == .right)
    #expect(existing.selection == arrow)
    #expect(existing.style == EditorStyle(tool: .select))

    var new = palette(tool: .note, editing: note, isNew: true)
    new.setColor(blue)
    new.setAlignment(.right)
    new.setLineWidth(points: 8)
    #expect(new.style.noteColor == blue)
    #expect(new.style.color == EditorStyle().color)
    #expect(new.style.noteAlignment == .right)
    #expect(new.style.alignment == EditorStyle().alignment)
    #expect(new.style.width == 8)
}

@Test func newNotesCentreTheirTextAndNewTextStaysLeft() {
    #expect(palette(tool: .note).alignment == .center)
    #expect(palette(tool: .note).verticalAlignment == .middle)
    #expect(palette(tool: .text).alignment == .left)
    var text = palette(tool: .text)
    text.setAlignment(.right)
    #expect(text.style.alignment == .right)
    #expect(text.style.noteAlignment == .center)
    var notes = palette(tool: .note)
    notes.setAlignment(.left)
    notes.setVerticalAlignment(.top)
    #expect(notes.canReset)
    notes.reset()
    #expect(notes.style.noteAlignment == .center)
    #expect(notes.style.verticalAlignment == .middle)
}

@Test func verticalAlignmentShowsForNotesAndSetsTheNoteOrTheNext() {
    #expect(palette(tool: .note).verticalAlignment == .middle)
    #expect(palette(tool: .text).verticalAlignment == nil)
    #expect(palette(tool: .arrow, selection: note).verticalAlignment == .top)
    #expect(palette(tool: .note, selection: arrow).verticalAlignment == nil)

    var typing = palette(tool: .note, editing: note, isNew: true)
    typing.setVerticalAlignment(.bottom)
    #expect(typing.editingText?.verticalAlignment == .bottom)
    #expect(typing.style.verticalAlignment == .bottom)

    var picked = palette(tool: .select, selection: note)
    picked.setVerticalAlignment(.bottom)
    #expect(picked.selection?.verticalAlignment == .bottom)
    #expect(picked.style.verticalAlignment == .middle)
}

@Test func eachOptionRowShowsForItsToolOrSelection() {
    #expect(palette(tool: .shape).shape == .rectangle)
    #expect(palette(tool: .arrow).shape == nil)
    #expect(palette(tool: .arrow, selection: box).shape == .rectangle)
    #expect(palette(tool: .shape, selection: arrow).shape == nil)
    #expect(palette(tool: .shape).finish == .outline)
    #expect(palette(tool: .shape, selection: arrow).finish == nil)
    #expect(palette(tool: .redact).redaction == .blur)
    #expect(palette(tool: .shape).redaction == nil)
    #expect(palette(tool: .spotlight).spotlight == SpotlightStyle())
    #expect(palette(tool: .arrow).spotlight == nil)
    #expect(palette(tool: .note).alignment == .center)
    #expect(palette(tool: .arrow).alignment == nil)
    #expect(palette(tool: .arrow, selection: note).alignment == .left)
    #expect(palette(tool: .text).sizesText)
    #expect(!palette(tool: .arrow).sizesText)
    #expect(palette(tool: .spotlight, editing: note).showsStyle)
    #expect(!palette(tool: .spotlight).showsStyle)
    #expect(!palette(tool: nil).showsStyle)
}

@Test func theWidthShownIsTheSelectionsInPoints() {
    #expect(palette(selection: arrow).shownWidth == 4)
    var odd = arrow
    odd.lineWidth = 13
    #expect(palette(selection: odd).shownWidth == 6.5)
    #expect(palette().shownWidth == EditorStyle().width)
}

@Test func theStepperStepsTheWidthOneStepAtATime() {
    var drawn = palette(tool: .arrow, selection: arrow)
    drawn.stepLineWidth(by: 1)
    #expect(drawn.selection?.lineWidth == 10)
    #expect(drawn.style.width == 5)
    drawn.stepLineWidth(by: -1)
    drawn.stepLineWidth(by: -1)
    #expect(drawn.selection?.lineWidth == 6)
    var odd = arrow
    odd.lineWidth = 7
    var fromOdd = palette(tool: .select, selection: odd)
    fromOdd.stepLineWidth(by: 1)
    #expect(fromOdd.selection?.lineWidth == 8)
    fromOdd.selection = odd
    fromOdd.stepLineWidth(by: -1)
    #expect(fromOdd.selection?.lineWidth == 6)
}

@Test func theStepperStopsAtTheThinnestAndThickest() {
    var thinnest = palette(tool: .pen)
    thinnest.style.width = 1
    thinnest.stepLineWidth(by: -1)
    #expect(thinnest.style.width == 1)
    var thickest = palette(tool: .pen)
    thickest.style.width = 16
    thickest.stepLineWidth(by: 1)
    #expect(thickest.style.width == 16)
}

@Test func aTypedSizeIsKeptWithinTheScaleAndRoundedToAHalfPoint() {
    var text = palette(tool: .text)
    text.setShownSize(13)
    #expect(text.shownSize == 13)
    #expect(abs(text.style.width - 13.0 / 6) < 0.0001)
    text.setShownSize(200)
    #expect(text.shownSize == 96)
    text.setShownSize(2)
    #expect(text.shownSize == 6)
    var line = palette(tool: .arrow)
    line.setShownSize(2.3)
    #expect(line.style.width == 2.5)
    line.setShownSize(0.2)
    #expect(line.style.width == 1)
    var note = palette(tool: .note)
    note.setShownSize(17)
    #expect(note.shownSize == 17)
}

@Test func theSizeMenuListsEachStepInTheShownUnits() {
    #expect(palette(tool: .arrow).sizeChoices == EditorStyle.widths)
    #expect(palette(tool: .text).sizeChoices == [6, 9, 12, 18, 24, 30, 36, 48, 60, 72, 96])
}

@Test func theStepperShowsTheWidthOrTheTextSize() {
    #expect(palette(tool: .arrow).shownSize == 4)
    #expect(palette(tool: .text).shownSize == 24)
    #expect(palette(tool: .note).shownSize == 20)
    #expect(palette(tool: .counter).shownSize == 24)
    #expect(palette(tool: .arrow, selection: note).shownSize == 14)
}

@Test func eachMarkHasItsOwnColourRow() {
    #expect(palette(tool: .arrow).colorRow == .line)
    #expect(palette(tool: .line).colorRow == .line)
    #expect(palette(tool: .pen).colorRow == .line)
    #expect(palette(tool: .highlight).colorRow == .highlighter)
    #expect(palette(tool: .shape).colorRow == .line)
    #expect(palette(tool: .text).colorRow == .text)
    #expect(palette(tool: .note).colorRow == .paper)
    #expect(palette(tool: .counter).colorRow == .counter)
    #expect(palette(tool: .arrow, selection: box).colorRow == .line)
    #expect(palette(tool: .arrow, editing: note).colorRow == .paper)
    #expect(palette(tool: .redact).colorRow == nil)
    #expect(palette(tool: .spotlight).colorRow == nil)
}

@Test func onlyPaperCanBeTransparent() {
    for tool in [EditorTool.arrow, .line, .shape, .pen, .highlight, .text, .counter] {
        #expect(palette(tool: tool).colorRow?.offersTransparent == false, "\(tool)")
    }
    #expect(palette(tool: .note).colorRow?.offersTransparent == true)
}

@Test func aTransparentColourRememberedFromAnOutlineDoesNotCarryToAToolWithoutTransparent() {
    var style = EditorStyle(tool: .shape)
    style.color = .clear
    style.highlightColor = .clear
    style.noteColor = .clear
    func next(_ tool: EditorTool) -> RGBA {
        AnnotationPalette(style: style, editingText: nil, editingTextIsNew: false, selection: nil, tool: tool, scale: 2, imageLength: 1000, sharedSpotlight: nil).nextColor
    }
    #expect(next(.note) == .clear)
    for tool in [EditorTool.arrow, .line, .shape, .pen, .text, .counter] {
        #expect(next(tool) == EditorStyle().color, "\(tool)")
    }
    #expect(next(.highlight) == EditorStyle().highlightColor)
}

@Test func aMarkAlreadyTransparentKeepsItsColour() {
    var clearArrow = arrow
    clearArrow.color = .clear
    #expect(palette(tool: .arrow, selection: clearArrow).color == .clear)
}

@Test func eachToolsControlsSitInOneRow() {
    #expect(palette(tool: .arrow).controls == [.width, .lineDash, .glow])
    #expect(palette(tool: .line).controls == [.width, .lineDash, .glow])
    #expect(palette(tool: .pen).controls == [.width, .penLine, .glow])
    #expect(palette(tool: .counter).controls == [.width, .glow])
    #expect(palette(tool: .shape).controls == [.finish, .width, .outline, .glow])
    #expect(palette(tool: .text).controls == [.width, .alignment])
    #expect(palette(tool: .note).controls == [.width, .alignment, .verticalAlignment])
    #expect(palette(tool: .redact).controls.isEmpty)
}

@Test func aFilledShapeTakesOneColour() {
    var drawn = palette(tool: .shape, selection: box)
    drawn.setFinish(.filled)
    #expect(drawn.selection?.color == red)
    #expect(drawn.selection?.fill == red)
    #expect(drawn.finish == .filled)
    drawn.setColor(blue)
    #expect(drawn.selection?.color == blue)
    #expect(drawn.selection?.fill == blue)
    drawn.setFinish(.outline)
    #expect(drawn.selection?.color == blue)
    #expect(drawn.selection?.fill == nil)

    var outlined = palette(tool: .shape, selection: box)
    outlined.setColor(blue)
    #expect(outlined.selection?.fill == nil)
}

@Test func aShapeSavedWithTwoColoursKeepsBothUntilAColourOrFinishIsPicked() {
    var two = box
    two.fill = blue
    var opened = palette(tool: .select, selection: two)
    #expect(opened.selection == two)
    #expect(opened.color == red)
    #expect(opened.finish == .filled)
    opened.setLineWidth(points: 8)
    opened.setShape(.ellipse)
    #expect(opened.selection?.color == red)
    #expect(opened.selection?.fill == blue)

    var recoloured = opened
    recoloured.setColor(RGBA.presets[3])
    #expect(recoloured.selection?.color == RGBA.presets[3])
    #expect(recoloured.selection?.fill == RGBA.presets[3])

    var outlined = opened
    outlined.setFinish(.outline)
    #expect(outlined.selection?.color == red)
    #expect(outlined.selection?.fill == nil)
}

@Test func pickingASavedShapeInLayersLeavesItsColoursAlone() {
    var twoColours = box
    twoColours.fill = blue
    var noOutline = twoColours
    noOutline.color = .clear
    for (saved, next) in [(twoColours, red), (noOutline, blue)] {
        var picked = palette(tool: .shape, selection: saved)
        picked.takeStyleOfSelection()
        #expect(picked.selection == saved)
        picked.selection = nil
        #expect(picked.color == next)
        #expect(picked.finish == .filled)
    }
}

@Test func aShapeSavedWithNoOutlineShowsItsFill() {
    var borderless = box
    borderless.color = .clear
    borderless.fill = blue
    var opened = palette(tool: .select, selection: borderless)
    #expect(opened.color == blue)
    #expect(opened.finish == .filled)
    opened.setFinish(.outline)
    #expect(opened.selection?.color == blue)
    #expect(opened.selection?.fill == nil)

    var style = EditorStyle(tool: .shape)
    style.color = .clear
    style.fill = blue
    var next = AnnotationPalette(style: style, editingText: nil, editingTextIsNew: false, selection: nil, tool: .shape, scale: 2, imageLength: 1000, sharedSpotlight: nil)
    #expect(next.color == blue)
    #expect(next.finish == .filled)
    next.setFinish(.outline)
    #expect(next.color == blue)
    #expect(next.finish == .outline)
}

@Test func aNotesOldTextColourStaysUntilThePaperChanges() {
    var old = note
    old.noteTextColor = blue
    var sized = palette(tool: .select, selection: old)
    sized.setShownSize(30)
    #expect(sized.selection?.noteTextColor == blue)
    sized.setColor(red)
    #expect(sized.selection?.noteTextColor == nil)

    var typed = palette(tool: .note, editing: old, isNew: false)
    typed.setColor(red)
    #expect(typed.editingText?.noteTextColor == nil)

    var next = palette(tool: .note, selection: old)
    next.takeStyleOfSelection()
    #expect(next.selection?.noteTextColor == blue)

    var reset = palette(tool: .select, selection: old)
    #expect(reset.canReset)
    reset.reset()
    #expect(reset.selection?.noteTextColor == nil)
}

@Test func theNextSpotlightTakesTheSharedLook() {
    var shared = palette(tool: .spotlight)
    shared.style.spotlight = SpotlightStyle(shape: .ellipse, effect: .darken, strength: 0.3, softEdge: 0.5)
    shared.sharedSpotlight = SpotlightStyle(shape: .rectangle, effect: .blur, strength: 0.7)
    #expect(shared.nextSpotlightStyle == SpotlightStyle(shape: .ellipse, effect: .blur, strength: 0.7, softEdge: 0.5))
}

@Test func resetOffersNothingUntilAnOptionIsChanged() {
    var arrowTool = palette(tool: .arrow)
    #expect(arrowTool.offersReset)
    #expect(!arrowTool.canReset)
    arrowTool.setColor(blue)
    #expect(arrowTool.canReset)
    arrowTool.reset()
    #expect(arrowTool.style.color == EditorStyle().color)
    #expect(!arrowTool.canReset)

    #expect(!palette(tool: .crop).offersReset)
    #expect(!palette(tool: .select).offersReset)
    #expect(!palette(tool: .crop).canReset)
}

@Test func resetPutsDrawingOptionsAndTheSelectionBackToTheirDefaults() {
    var drawn = palette(tool: .shape, selection: box)
    drawn.setColor(blue)
    drawn.setLineWidth(points: 16)
    drawn.setFinish(.filled)
    drawn.setShape(.ellipse)
    drawn.style.customColors[.stroke] = blue
    #expect(drawn.canReset)
    drawn.reset()
    let defaults = EditorStyle()
    #expect(drawn.style.color == defaults.color)
    #expect(drawn.style.width == defaults.width)
    #expect(drawn.style.fill == nil)
    #expect(drawn.style.shape == defaults.shape)
    #expect(drawn.selection?.color == defaults.color)
    #expect(drawn.selection?.lineWidth == defaults.width * 2)
    #expect(drawn.selection?.fill == nil)
    #expect(drawn.shape == .rectangle)
    #expect(drawn.style.customColors == [.stroke: blue])
    #expect(!drawn.canReset)
}

@Test func thePenOffersSmoothOrAsDrawnForItsNextStroke() {
    #expect(palette(tool: .pen).penLine == .smooth)
    #expect(palette(tool: .arrow).penLine == nil)
    let stroke = Annotation(kind: .freehand([.zero, CGPoint(x: 10, y: 10)]), color: red, lineWidth: 4)
    #expect(palette(tool: .pen, selection: stroke).penLine == .smooth)
    #expect(palette(tool: .select, selection: stroke).penLine == nil)

    var drawing = palette(tool: .pen, selection: stroke)
    drawing.setPenLine(.asDrawn)
    #expect(drawing.penLine == .asDrawn)
    #expect(drawing.selection == stroke)
    #expect(drawing.canReset)
    drawing.reset()
    #expect(drawing.penLine == .smooth)
}

@Test func resetKeepsEachToolsOwnDefaultColour() {
    var noting = palette(tool: .note)
    noting.setColor(blue)
    noting.reset()
    #expect(noting.style.noteColor == EditorStyle().noteColor)
    #expect(noting.style.color == EditorStyle().color)

    var highlighting = palette(tool: .highlight)
    highlighting.setColor(blue)
    highlighting.reset()
    #expect(highlighting.style.highlightColor == EditorStyle().highlightColor)
}

@Test func resetPutsRedactionBackToABlurOfTheDefaultAmount() {
    var redacting = palette(tool: .redact)
    #expect(!redacting.canReset)
    redacting.setRedaction(.pixelate)
    redacting.setRedactionAmount(0.05)
    #expect(redacting.canReset)
    redacting.reset()
    #expect(redacting.style.redaction == .blur)
    #expect(redacting.style.redactionAmount == Redaction.defaultAmount)
    #expect(!redacting.canReset)
}

@Test func resetPutsEverySpotlightsLookBackToo() {
    let dimmed = SpotlightStyle(shape: .ellipse, effect: .blur, strength: 0.8, softEdge: 0.6)
    var spotlighting = AnnotationPalette(
        style: EditorStyle(tool: .spotlight, spotlight: dimmed), editingText: nil, editingTextIsNew: false, selection: nil,
        tool: .spotlight, scale: 1, imageLength: 1000, sharedSpotlight: dimmed
    )
    #expect(spotlighting.canReset)
    spotlighting.reset()
    #expect(spotlighting.nextSpotlightStyle == SpotlightStyle())
    #expect(spotlighting.sharedSpotlight == SpotlightStyle(shape: .ellipse, effect: .darken, strength: 0.5, softEdge: 0.6))
    #expect(spotlighting.style.spotlight == SpotlightStyle())
    #expect(!spotlighting.canReset)
}

@Test func resetIgnoresALockedSelectionTheEditorWontRestyle() {
    var locked = arrow
    locked.isLocked = true
    let picked = palette(tool: .select, selection: locked)
    #expect(!picked.canReset)
    var drawing = palette(tool: .arrow, selection: locked)
    drawing.style.color = blue
    #expect(drawing.canReset)
}

@Test func aLayerPickedWithItsToolGivesTheNextMarkItsStyle() {
    var dashed = arrow
    dashed.lineDash = .dashed
    var picked = palette(tool: .arrow, selection: dashed)
    picked.style.color = blue
    picked.takeStyleOfSelection()
    #expect(picked.style.color == red)
    #expect(picked.style.width == 4)
    #expect(picked.style.lineDash == .dashed)
    #expect(picked.selection == dashed)

    var ellipse = box
    ellipse.kind = .shape(.ellipse, rect: CGRect(x: 0, y: 0, width: 50, height: 50))
    ellipse.fill = blue
    var shaped = palette(tool: .shape, selection: ellipse)
    shaped.takeStyleOfSelection()
    #expect(shaped.style.shape == .ellipse)
    #expect(shaped.style.fill == red)

    var noted = palette(tool: .note, selection: note)
    noted.takeStyleOfSelection()
    #expect(noted.style.noteColor == note.color)
    #expect(noted.style.color == EditorStyle().color)

    var selecting = palette(tool: .select, selection: dashed)
    selecting.takeStyleOfSelection()
    #expect(selecting.style == EditorStyle(tool: .select))
    var typing = palette(tool: .arrow, selection: dashed, editing: note)
    typing.takeStyleOfSelection()
    #expect(typing.style == EditorStyle(tool: .arrow))
}
