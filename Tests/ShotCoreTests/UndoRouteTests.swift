import Testing
@testable import ShotCore

@Test func undoGoesToTheFieldsTypingFirstThenEndsEditingForTheEditorButARedoWhileTypingGoesNowhere() {
    let cases: [(editingField: Bool, fieldCan: Bool, editorCan: Bool, redo: Bool, finishingRecords: Bool, route: UndoRoute)] = [
        (false, false, true, false, false, .editor),
        (false, false, false, false, false, .none),
        (false, true, true, false, false, .editor),
        (true, true, true, false, false, .field),
        (true, true, false, false, false, .field),
        (true, false, true, false, false, .finishEditingThenEditor),
        (true, false, false, false, false, .none),
        (true, false, true, true, true, .none),
        (true, true, true, true, true, .field),
        (true, false, true, true, false, .finishEditingThenEditor),
        (true, false, true, false, true, .finishEditingThenEditor),
    ]
    for test in cases {
        let route = UndoRoute.choose(editingField: test.editingField, fieldCan: test.fieldCan, editorCan: test.editorCan, redo: test.redo, finishingRecords: test.finishingRecords)
        #expect(route == test.route, "\(test)")
    }
}
