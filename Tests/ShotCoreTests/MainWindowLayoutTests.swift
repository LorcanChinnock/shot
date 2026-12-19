import Testing
@testable import ShotCore

@Test func mainWindowSidebarFitsBesideAWidePage() {
    let sidebar = 228.0
    let narrowest = sidebar + MainWindowLayout.minContentWidth
    #expect(MainWindowLayout.sidebarFits(windowWidth: 1224, sidebarWidth: sidebar))
    #expect(MainWindowLayout.sidebarFits(windowWidth: narrowest, sidebarWidth: sidebar))
    #expect(!MainWindowLayout.sidebarFits(windowWidth: narrowest - 1, sidebarWidth: sidebar))
    #expect(!MainWindowLayout.sidebarFits(windowWidth: 720, sidebarWidth: sidebar))
}

@Test(arguments: [
    (1224.0, true, false, true), (1224.0, false, true, false),
    (720.0, true, false, false), (720.0, false, true, true),
])
func mainWindowSidebarFollowsItsButtonWhereItFitsAndHidesUntilRevealedWhereItDoesnt(windowWidth: Double, wanted: Bool, revealed: Bool, shows: Bool) {
    #expect(MainWindowLayout.showsSidebar(windowWidth: windowWidth, sidebarWidth: 228, wanted: wanted, revealed: revealed) == shows)
}

@Test func mainWindowNarrowestWidthHidesTheSidebar() {
    #expect(!MainWindowLayout.sidebarFits(windowWidth: MainWindowLayout.minWidth, sidebarWidth: 150))
}
