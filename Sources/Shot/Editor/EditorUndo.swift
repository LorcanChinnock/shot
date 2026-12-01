import AppKit
import ShotCore

@MainActor
struct EditorUndo {
    let canUndo: () -> Bool
    let canRedo: () -> Bool
    let undo: () -> Void
    let redo: () -> Void
    let finishEditing: () -> Void
    let isTypingOnCanvas: () -> Bool

    func route(redo: Bool, in window: NSWindow) -> UndoRoute {
        let field = window.firstResponder as? NSText
        let typing = field?.undoManager
        return UndoRoute.choose(
            editingField: field != nil,
            fieldCan: (redo ? typing?.canRedo : typing?.canUndo) ?? false,
            editorCan: redo ? canRedo() : canUndo(),
            redo: redo,
            finishingRecords: isTypingOnCanvas()
        )
    }

    func perform(redo: Bool, in window: NSWindow) {
        switch route(redo: redo, in: window) {
        case .field:
            let typing = window.firstResponder?.undoManager
            if redo {
                typing?.redo()
            } else {
                typing?.undo()
            }
        case .finishEditingThenEditor:
            finishEditing()
            redo ? self.redo() : undo()
        case .editor:
            redo ? self.redo() : undo()
        case .none:
            break
        }
    }

    static func command(in event: NSEvent) -> (isUndo: Bool, redo: Bool) {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard event.charactersIgnoringModifiers?.lowercased() == "z", flags == .command || flags == [.command, .shift] else {
            return (false, false)
        }
        return (true, flags.contains(.shift))
    }
}
