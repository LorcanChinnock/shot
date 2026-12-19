import Testing
@testable import ShotCore

struct MainWindowSearchCase: Sendable {
    var query: String
    var page: MainWindowSearch.Page
    var settingsMatch: Bool
    var showAllCaptures: Bool
    var expected: MainWindowSearch.Content
}

@Test(arguments: [
    MainWindowSearchCase(query: "", page: .library, settingsMatch: false, showAllCaptures: false, expected: .page),
    MainWindowSearchCase(query: "   ", page: .settings, settingsMatch: true, showAllCaptures: true, expected: .page),
    MainWindowSearchCase(query: "invoice", page: .library, settingsMatch: false, showAllCaptures: false, expected: .filteredLibrary),
    MainWindowSearchCase(query: "shadow", page: .library, settingsMatch: true, showAllCaptures: false, expected: .results),
    MainWindowSearchCase(query: "invoice", page: .settings, settingsMatch: false, showAllCaptures: false, expected: .results),
    MainWindowSearchCase(query: "shadow", page: .settings, settingsMatch: true, showAllCaptures: false, expected: .results),
    MainWindowSearchCase(query: "shadow", page: .library, settingsMatch: true, showAllCaptures: true, expected: .filteredLibrary),
    MainWindowSearchCase(query: "shadow", page: .settings, settingsMatch: true, showAllCaptures: true, expected: .filteredLibrary),
])
func mainWindowSearchShowsThePageTheFilteredLibraryOrResults(_ search: MainWindowSearchCase) {
    let content = MainWindowSearch.content(query: search.query, page: search.page, settingsMatch: search.settingsMatch, showAllCaptures: search.showAllCaptures)
    #expect(content == search.expected)
}

@Test func mainWindowSearchShowsAtMostEightCaptures() {
    #expect(MainWindowSearch.shownCaptures(of: 0) == 0)
    #expect(MainWindowSearch.shownCaptures(of: 3) == 3)
    #expect(MainWindowSearch.shownCaptures(of: 120) == MainWindowSearch.captureLimit)
}

@Test func mainWindowSearchSnippetKeepsWholeWordsAroundTheMatch() {
    let text = TextSearch.searchable("Checkout page: the modal has a drop shadow 2px too dark on the left edge")
    let snippet = MainWindowSearch.snippet(of: "Shadow", in: text, around: 12)
    #expect(snippet == "…has a drop shadow 2px too…")
}

@Test func mainWindowSearchSnippetHasNoEllipsisAtTheEnds() {
    #expect(MainWindowSearch.snippet(of: "shadow", in: "shadow", around: 12) == "shadow")
    #expect(MainWindowSearch.snippet(of: "remove", in: "remove shadow", around: 12) == "remove shadow")
}

@Test func mainWindowSearchSnippetIsNilWithoutAMatch() {
    #expect(MainWindowSearch.snippet(of: "invoice", in: "remove shadow") == nil)
    #expect(MainWindowSearch.snippet(of: "  ", in: "remove shadow") == nil)
}
