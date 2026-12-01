import Foundation

public enum MainWindowSearch {
    public enum Page: Sendable {
        case library, settings
    }

    public enum Content: Equatable, Sendable {
        case page
        case filteredLibrary
        case results
    }

    public static let captureLimit = 8

    public static func content(query: String, page: Page, settingsMatch: Bool, showAllCaptures: Bool) -> Content {
        guard !SettingsSearch.terms(query).isEmpty else {
            return .page
        }
        if showAllCaptures {
            return .filteredLibrary
        }
        switch page {
        case .library: return settingsMatch ? .results : .filteredLibrary
        case .settings: return .results
        }
    }

    public static func shownCaptures(of matches: Int) -> Int {
        min(max(matches, 0), captureLimit)
    }

    public static func snippet(of query: String, in text: String, around radius: Int = 24) -> String? {
        guard let wanted = TextSearch.query(query), let match = text.range(of: wanted) else {
            return nil
        }
        let lower = text.index(match.lowerBound, offsetBy: -radius, limitedBy: text.startIndex) ?? text.startIndex
        let upper = text.index(match.upperBound, offsetBy: radius, limitedBy: text.endIndex) ?? text.endIndex
        var start = lower
        if start != text.startIndex, let space = text[start..<match.lowerBound].firstIndex(where: \.isWhitespace) {
            start = text.index(after: space)
        }
        var end = upper
        if end != text.endIndex, let space = text[match.upperBound..<end].lastIndex(where: \.isWhitespace) {
            end = space
        }
        let words = text[start..<end].split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return (start == text.startIndex ? "" : "…") + words + (end == text.endIndex ? "" : "…")
    }
}
