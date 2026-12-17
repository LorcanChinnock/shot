import CoreGraphics
import Testing

@testable import ShotCore

@Suite struct EditorMenuTests {
    private let arrow = Annotation(kind: .arrow(from: .zero, to: CGPoint(x: 40, y: 40)), color: RGBA.presets[0], lineWidth: 4)
    private let note = Annotation(kind: .note("Hi", rect: CGRect(x: 0, y: 0, width: 80, height: 40)), color: RGBA.presets[0], lineWidth: 4)

    private func state(_ surface: EditorMenu.Surface = .canvas, arrange: Bool = true, copy: Bool = true, paste: Bool = false) -> EditorMenu.Marks {
        EditorMenu.Marks(surface: surface, canArrange: arrange, canCopyStyle: copy, canPasteStyle: paste)
    }

    private func commands(_ groups: [[EditorMenuItem]]) -> [[EditorMenuCommand]] {
        groups.map { $0.map(\.command) }
    }

    @Test func markOnCanvasHidesWhatDoesNotApply() {
        #expect(commands(EditorMenu.marks([arrow], state(arrange: false))) == [[.cut, .copy, .duplicate, .delete], [.lock, .copyStyle]])
    }

    @Test func textMarkOffersEditing() {
        #expect(commands(EditorMenu.marks([note], state())).first == [.editText])
    }

    @Test func layersAddRenameAndHide() {
        let groups = commands(EditorMenu.marks([arrow], state(.layers)))
        #expect(groups.first == [.rename])
        #expect(groups.last == [.arrange, .lock, .hide, .copyStyle])
    }

    @Test func severalMarksDimCutAndCopy() {
        let groups = EditorMenu.marks([arrow, note], state(paste: true))
        #expect(groups.first?.map(\.isEnabled) == [false, false, true, true])
        #expect(commands(groups).last == [.arrange, .lock, .pasteStyle])
    }

    @Test func lockedMarkOnCanvasOffersUnlock() {
        var locked = arrow
        locked.isLocked = true
        #expect(commands(EditorMenu.marks([locked], state())) == [[.unlock], [.copy, .copyStyle]])
    }

    @Test func lockedMarkInLayersCannotBeCutOrDeleted() {
        var locked = note
        locked.isLocked = true
        let groups = EditorMenu.marks([locked], state(.layers))
        #expect(commands(groups).contains([.cut, .copy, .duplicate]))
        #expect(groups.flatMap { $0 }.first { $0.command == .cut }?.isEnabled == false)
    }

    @Test func emptyCanvasDimsPasteAndHidesZoom() {
        let groups = EditorMenu.canvas(hasMarks: false, canPaste: false, isZoomed: false)
        #expect(commands(groups) == [[.copyImage, .paste], [.addImage, .addSticker]])
        #expect(groups[0][1].isEnabled == false)
    }

    @Test func timelineClipAndAnnotationDiffer() {
        var clip = EditorMenu.TimelineItem()
        clip.canSplit = true
        clip.canDelete = true
        #expect(commands(EditorMenu.timeline(clip)) == [[.splitHere, .deleteClip]])
        var annotation = clip
        annotation.isAnnotation = true
        annotation.canArrange = true
        #expect(commands(EditorMenu.timeline(annotation)) == [[.rename], [.delete], [.arrange]])
    }

    @Test func arrangeOpensFourMoves() {
        #expect(EditorMenuCommand.arrange.submenu.map(\.title).count == 4)
        #expect(EditorMenuCommand.delete.submenu.isEmpty)
    }
}
