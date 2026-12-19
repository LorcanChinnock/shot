import Foundation
import Testing
@testable import ShotCore

private let home = URL(fileURLWithPath: "/Users/sam")

@Test(arguments: [
    ("/Users/sam/Pictures/Shot", "/Users/sam", "Pictures/Shot"),
    ("/Users/sam/Pictures/Shot/", "/Users/sam/", "Pictures/Shot"),
    ("/Volumes/Work/Shots", "/Users/sam", "/Volumes/Work/Shots"),
    ("/Users/samuel/Shots", "/Users/sam", "/Users/samuel/Shots"),
])
func galleryFolderPathStartsFromTheHomeFolderAndIsWholeOutsideIt(folder: String, home: String, shown: String) {
    #expect(Gallery.folderPath(URL(fileURLWithPath: folder), home: URL(fileURLWithPath: home)) == shown)
}

@Test func galleryFolderPathUsesTheNamesFinderShows() {
    let german = ["/Users/sam/Pictures": "Bilder", "/Users/sam": "sam"]
    let path = Gallery.folderPath(URL(fileURLWithPath: "/Users/sam/Pictures/Shot"), home: home) { german[$0] ?? ($0 as NSString).lastPathComponent }
    #expect(path == "Bilder/Shot")
    #expect(Gallery.folderPath(home, home: home) { german[$0] ?? "?" } == "sam")
}

@Test func galleryTrashFanShowsUpToThreeCards() {
    #expect(Gallery.trashFan(count: 0).isEmpty)
    #expect(Gallery.trashFan(count: 1).count == 1)
    #expect(Gallery.trashFan(count: 2).count == 2)
    #expect(Gallery.trashFan(count: 40).count == 3)
}

@Test func keyComboKeycapsListModifiersInMenuOrder() {
    let shot = KeyCombo(keyCode: 21, modifiers: KeyCombo.command | KeyCombo.shift)
    #expect(shot.keycaps == ["⇧", "⌘", "4"])
    let all = KeyCombo(keyCode: 0, modifiers: KeyCombo.command | KeyCombo.shift | KeyCombo.option | KeyCombo.control)
    #expect(all.keycaps == ["⌃", "⌥", "⇧", "⌘", "A"])
    #expect(KeyCombo(keyCode: 122, modifiers: 0).keycaps == ["F1"])
}
