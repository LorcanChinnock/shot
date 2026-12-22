import Testing
@testable import ShotCore

private let login = ["General", "Behaviour", "Open Shot at login", "Start Shot when you log in to your Mac."]

@Test func settingsSearchStartsWithTheFirstWord() {
    #expect(!SettingsSearch.isSearching(""))
    #expect(!SettingsSearch.isSearching("  \n"))
    #expect(SettingsSearch.isSearching(" login "))
}

@Test(arguments: [
    ("login", true), ("Open Shot", true), ("microphone", false),
    ("your mac", true), ("behaviour", true), ("general", true),
    ("mac login", true), ("login camera", false), ("LOGIN", true),
    ("", true), ("   ", true),
])
func settingsSearchFindsARowByItsNameDescriptionOrSectionWhenEveryWordMatches(query: String, matches: Bool) {
    #expect(SettingsSearch.matches(query, in: login) == matches)
}

@Test(arguments: [
    ("reglages", "Réglages"),
    ("Réglages", "reglages"),
    ("shot's", "Shot’s windows, panels and toasts."),
    ("ｓｏｕｎｄ", "Play capture sound"),
    ("録画", "画面録画"),
])
func settingsSearchIgnoresCaseAccentsApostrophesWidthAndMissingSpaces(query: String, row: String) {
    #expect(SettingsSearch.matches(query, in: [row]))
}

@Test func settingsSearchTermsDropBlankSpace() {
    #expect(SettingsSearch.terms(" \n ").isEmpty)
    #expect(SettingsSearch.terms("  Play  Sound ") == ["play", "sound"])
}

@Test func settingsArrowKeysStopAtTheFirstAndLastSection() {
    #expect(SettingsSearch.step(from: 0, by: 1, count: 6) == 1)
    #expect(SettingsSearch.step(from: 0, by: -1, count: 6) == 0)
    #expect(SettingsSearch.step(from: 5, by: 1, count: 6) == 5)
    #expect(SettingsSearch.step(from: 3, by: -1, count: 6) == 2)
    #expect(SettingsSearch.step(from: 0, by: 1, count: 0) == 0)
}
