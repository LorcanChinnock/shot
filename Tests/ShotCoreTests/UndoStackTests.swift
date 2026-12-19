import Testing
@testable import ShotCore

@Test func anEmptyStackHasNothingToUndoOrRedo() {
    var stack = UndoStack<Int>()
    #expect(!stack.canUndo)
    #expect(!stack.canRedo)
    let undone = stack.undo(from: 1)
    let redone = stack.redo(from: 1)
    #expect(undone == nil)
    #expect(redone == nil)
}

@Test func undoReturnsTheRecordedStateAndRedoReturnsTheOneUndone() {
    var stack = UndoStack<Int>()
    stack.record(1)
    let undone = stack.undo(from: 2)
    #expect(undone == 1)
    #expect(stack.canRedo)
    let redone = stack.redo(from: 1)
    #expect(redone == 2)
    #expect(!stack.canRedo)
}

@Test func recordingClearsWhatCouldBeRedone() {
    var stack = UndoStack<Int>()
    stack.record(1)
    _ = stack.undo(from: 2)
    stack.record(1)
    #expect(!stack.canRedo)
}

@Test func onlyTheSameKeyAsTheLastStepContinuesIt() {
    var stack = UndoStack<Int>()
    stack.record(1, coalescing: "colour")
    #expect(stack.continuesStep(coalescing: "colour"))
    #expect(!stack.continuesStep(coalescing: "size"))
    #expect(!stack.continuesStep(coalescing: nil))
}

@Test func aStepWithoutAKeyIsNeverContinued() {
    var stack = UndoStack<Int>()
    stack.record(1, coalescing: "colour")
    stack.record(2)
    #expect(!stack.continuesStep(coalescing: "colour"))
    #expect(!stack.continuesStep(coalescing: nil))
}

@Test func stoppingCoalescingEndsTheStep() {
    var stack = UndoStack<Int>()
    stack.record(1, coalescing: "colour")
    stack.stopCoalescing()
    #expect(!stack.continuesStep(coalescing: "colour"))
}

@Test func aStateThatEndsWhereItBeganIsNoStep() {
    var stack = UndoStack<Int>()
    let unchanged = stack.record(1, endingAt: 1)
    #expect(!unchanged)
    #expect(!stack.canUndo)
    let changed = stack.record(1, endingAt: 2)
    #expect(changed)
    #expect(stack.canUndo)
}
