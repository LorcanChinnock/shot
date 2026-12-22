import CoreGraphics
import Foundation
import Testing
@testable import ShotCore

@Test func theToolGroupHoldsItsButtonsInTheBoardsOrder() {
    #expect(EditorToolbarLayout.drawingTools == [.select, .arrow, .line, .shape, .pen, .text, .note, .callout, .highlight, .spotlight, .redact, .counter])
    #expect(EditorToolbarLayout.afterDivider == [.crop])
}

@Test func everyToolButTheHandHasOneButton() {
    let grouped = EditorToolbarLayout.groupedTools
    #expect(Set(grouped).count == grouped.count)
    #expect(Set(grouped) == Set(EditorTool.allCases).subtracting([.hand]))
}

@Test func theHandToolSelectsNoButton() {
    #expect(EditorToolbarLayout.selectedButton(for: .hand) == nil)
    #expect(EditorToolbarLayout.selectedButton(for: .crop) == .crop)
    #expect(EditorToolbarLayout.selectedButton(for: .arrow) == .arrow)
}

@Test func theSizeLabelGroupsThousandsForTheLocale() {
    let size = CGSize(width: 1040, height: 600)
    #expect(EditorToolbarLayout.sizeLabel(size, locale: Locale(identifier: "en_US")) == "1,040 × 600")
    #expect(EditorToolbarLayout.sizeLabel(size, locale: Locale(identifier: "de_DE")) == "1.040 × 600")
    #expect(EditorToolbarLayout.sizeLabel(CGSize(width: 99.6, height: 12.2), locale: Locale(identifier: "en_US")) == "100 × 12")
}

@Test func theShareMenuMatchesTheBoard() {
    #expect(EditorShareAction.allCases == [.copyImage, .copyPath, .saveAs, .showInFinder, .pin])
    #expect(EditorShareAction.allCases.filter(\.startsSection) == [.saveAs])
    #expect(EditorShareAction.allCases.compactMap(\.shortcut) == ["⌘C"])
}

@Test func onlyTheActionsThatPointAtTheFileSaveFirst() {
    #expect(EditorShareAction.allCases.filter { $0.savesFirst(isDirty: true) } == [.copyPath, .showInFinder])
    #expect(EditorShareAction.allCases.allSatisfy { !$0.savesFirst(isDirty: false) })
}
