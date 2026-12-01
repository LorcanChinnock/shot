import Foundation

public struct CaptureText: Equatable, Sendable {
    public struct Word: Equatable, Sendable {
        public var text: String
        public var box: CGRect

        public init(text: String, box: CGRect) {
            self.text = text
            self.box = box
        }
    }

    public struct Line: Equatable, Sendable {
        public var text: String
        public var box: CGRect
        public var confidence: Double
        public var words: [Word]

        public init(text: String, box: CGRect, confidence: Double = 1, words: [Word] = []) {
            self.text = text
            self.box = box
            self.confidence = confidence
            self.words = words
        }

        public static func wordRanges(in text: String) -> [Range<String.Index>] {
            var ranges: [Range<String.Index>] = []
            var start: String.Index?
            for index in text.indices {
                if text[index].isWhitespace {
                    if let begun = start {
                        ranges.append(begun ..< index)
                        start = nil
                    }
                } else if start == nil {
                    start = index
                }
            }
            if let start {
                ranges.append(start ..< text.endIndex)
            }
            return ranges
        }
    }

    public var width: Int
    public var height: Int
    public var lines: [Line]

    public init(width: Int, height: Int, lines: [Line]) {
        self.width = width
        self.height = height
        self.lines = lines
    }

    public var string: String {
        lines.map(\.text).joined(separator: "\n")
    }

    public static func readingOrder(_ lines: [Line]) -> [Line] {
        var rows: [[Line]] = []
        for line in lines.sorted(by: { $0.box.minY < $1.box.minY }) {
            if let first = rows.last?.first, line.box.midY <= first.box.maxY {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        return rows.flatMap { $0.sorted { $0.box.minX < $1.box.minX } }
    }
}
