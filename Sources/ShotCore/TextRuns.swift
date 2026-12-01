import CoreGraphics
import Foundation

public struct TextRun: Equatable, Sendable {
    public var length: Int
    public var size: CGFloat

    public init(length: Int, size: CGFloat) {
        self.length = length
        self.size = size
    }
}

public struct TextRuns: Equatable, Sendable {
    public private(set) var runs: [TextRun]

    static let tolerance: CGFloat = 0.001

    public init(_ runs: [TextRun]) {
        var merged: [TextRun] = []
        for run in runs where run.length > 0 {
            if let last = merged.last, abs(last.size - run.size) < Self.tolerance {
                merged[merged.count - 1].length += run.length
            } else {
                merged.append(run)
            }
        }
        self.runs = merged
    }

    public init(length: Int, size: CGFloat) {
        self.init([TextRun(length: length, size: size)])
    }

    public var length: Int { runs.reduce(0) { $0 + $1.length } }

    public var isUniform: Bool { runs.count <= 1 }

    public var largest: CGFloat? { runs.map(\.size).max() }

    public func runs(in range: Range<Int>) -> [TextRun] {
        var start = 0
        var slices: [TextRun] = []
        for run in runs {
            let end = start + run.length
            let low = max(start, range.lowerBound), high = min(end, range.upperBound)
            if low < high {
                slices.append(TextRun(length: high - low, size: run.size))
            }
            start = end
        }
        return slices
    }

    public func isClose(to other: TextRuns) -> Bool {
        runs.count == other.runs.count && zip(runs, other.runs).allSatisfy { $0.length == $1.length && abs($0.size - $1.size) < 0.01 }
    }

    public func size(at index: Int) -> CGFloat? {
        guard index >= 0 else {
            return nil
        }
        var start = 0
        for run in runs {
            if index < start + run.length {
                return run.size
            }
            start += run.length
        }
        return nil
    }

    public func caretSize(at offset: Int) -> CGFloat? {
        size(at: min(offset, length) - 1) ?? runs.first?.size
    }

    public func uniformSize(in range: Range<Int>) -> CGFloat? {
        guard !range.isEmpty else {
            return caretSize(at: range.lowerBound)
        }
        let sizes = runs(in: range).map(\.size)
        guard let first = sizes.first, sizes.allSatisfy({ abs($0 - first) < Self.tolerance }) else {
            return nil
        }
        return first
    }

    public func largest(in range: Range<Int>) -> CGFloat? {
        runs(in: range).map(\.size).max()
    }

    public func replacing(_ range: Range<Int>, withCount count: Int, fallback: CGFloat) -> TextRuns {
        let range = clamped(range)
        let size = size(at: range.lowerBound - 1) ?? size(at: range.upperBound) ?? fallback
        return TextRuns(runs(in: 0..<range.lowerBound) + [TextRun(length: count, size: size)] + runs(in: range.upperBound..<length))
    }

    public func edited(from old: String, to new: String, fallback: CGFloat) -> TextRuns {
        let before = Array(old.utf16), after = Array(new.utf16)
        var prefix = 0
        while prefix < before.count, prefix < after.count, before[prefix] == after[prefix] {
            prefix += 1
        }
        var suffix = 0
        while suffix < before.count - prefix, suffix < after.count - prefix, before[before.count - 1 - suffix] == after[after.count - 1 - suffix] {
            suffix += 1
        }
        return replacing(prefix..<(before.count - suffix), withCount: after.count - prefix - suffix, fallback: fallback)
    }

    public func setting(_ size: CGFloat, in range: Range<Int>) -> TextRuns {
        let range = clamped(range)
        return TextRuns(runs(in: 0..<range.lowerBound) + [TextRun(length: range.count, size: size)] + runs(in: range.upperBound..<length))
    }

    public func mapping(in range: Range<Int>, _ transform: (CGFloat) -> CGFloat) -> TextRuns {
        let range = clamped(range)
        let inside = runs(in: range).map { TextRun(length: $0.length, size: transform($0.size)) }
        return TextRuns(runs(in: 0..<range.lowerBound) + inside + runs(in: range.upperBound..<length))
    }

    private func clamped(_ range: Range<Int>) -> Range<Int> {
        let low = min(max(range.lowerBound, 0), length)
        return low..<min(max(range.upperBound, low), length)
    }
}
