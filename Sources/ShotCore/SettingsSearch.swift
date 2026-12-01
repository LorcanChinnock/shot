import Foundation

public enum SettingsSearch {
    public static func terms(_ query: String) -> [String] {
        fold(query).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func isSearching(_ query: String) -> Bool {
        !terms(query).isEmpty
    }

    public static func matches(_ query: String, in fields: [String]) -> Bool {
        let words = terms(query)
        guard !words.isEmpty else {
            return true
        }
        let text = fold(fields.joined(separator: "\n"))
        return words.allSatisfy(text.contains)
    }

    public static func step(from index: Int, by offset: Int, count: Int) -> Int {
        guard count > 0 else {
            return 0
        }
        return min(max(index + offset, 0), count - 1)
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "\u{2019}", with: "'")
    }
}
