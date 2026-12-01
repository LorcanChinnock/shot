import Foundation

public struct UpdateOffer: Equatable, Sendable {
    public enum Stage: Equatable, Sendable {
        case notDownloaded
        case downloaded
        case installing
    }

    public var version: String
    public var build: String
    public var installedVersion: String
    public var installedBuild: String
    public var stage: Stage
    public var isCritical: Bool
    public var isMajorUpgrade: Bool
    public var isInformationOnly: Bool
    public var highlights: [String]

    public init(
        version: String, build: String, installedVersion: String, installedBuild: String, stage: Stage = .notDownloaded,
        isCritical: Bool = false, isMajorUpgrade: Bool = false, isInformationOnly: Bool = false, highlights: [String] = []
    ) {
        self.version = version
        self.build = build
        self.installedVersion = installedVersion
        self.installedBuild = installedBuild
        self.stage = stage
        self.isCritical = isCritical
        self.isMajorUpgrade = isMajorUpgrade
        self.isInformationOnly = isInformationOnly
        self.highlights = highlights
    }

    public var versions: (new: String, installed: String) {
        guard version == installedVersion else {
            return (version, installedVersion)
        }
        return ("\(version) (\(build))", "\(installedVersion) (\(installedBuild))")
    }
}

public struct UpdatePromptButtons: Equatable, Sendable {
    public enum Install: Equatable, Sendable {
        case installAndRelaunch
        case learnMore
    }

    public enum Later: Equatable, Sendable {
        case hidden
        case later
        case installOnQuit
    }

    public var install: Install
    public var later: Later
    public var showsSkip: Bool
    public var showsAutomaticInstall: Bool

    public init(offer: UpdateOffer, automaticallyChecks: Bool, allowsAutomaticUpdates: Bool) {
        install = offer.isInformationOnly ? .learnMore : .installAndRelaunch
        let mustInstall = offer.isCritical && !offer.isMajorUpgrade
        showsSkip = !mustInstall
        if mustInstall || !automaticallyChecks {
            later = .hidden
        } else {
            later = offer.stage == .installing ? .installOnQuit : .later
        }
        showsAutomaticInstall = allowsAutomaticUpdates && !offer.isInformationOnly
    }
}

public struct UpdateDownloadProgress: Equatable, Sendable {
    public private(set) var received: UInt64 = 0
    public private(set) var expected: UInt64?

    public init() {}

    public mutating func expect(_ length: UInt64) {
        expected = length > 0 ? length : nil
    }

    public mutating func receive(_ length: UInt64) {
        received += length
    }

    public var fraction: Double? {
        guard let expected, expected > 0 else {
            return nil
        }
        return min(Double(received) / Double(expected), 1)
    }

    public func sizes(_ format: (UInt64) -> String) -> (received: String, total: String?) {
        (format(received), expected.map { format(max($0, received)) })
    }
}

public enum ReleaseHighlights {
    public enum Format: Sendable {
        case markdown
        case html
        case plainText
    }

    public static func parse(_ notes: String, format: Format) -> [String] {
        let items: [String]
        switch format {
        case .html:
            items = htmlItems(notes)
        case .markdown, .plainText:
            items = notes.components(separatedBy: .newlines).compactMap(bulletText)
        }
        return items.map(clean).filter { !$0.isEmpty }
    }

    public static func format(mimeType: String?, pathExtension: String?) -> Format {
        let mime = mimeType?.lowercased() ?? ""
        let ext = pathExtension?.lowercased() ?? ""
        if mime == "text/markdown" || ext == "md" || ext == "markdown" {
            return .markdown
        }
        if mime == "text/plain" || ext == "txt" {
            return .plainText
        }
        return .html
    }

    private static func bulletText(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        for marker in ["* ", "- ", "+ ", "• "] where trimmed.hasPrefix(marker) {
            return String(trimmed.dropFirst(marker.count))
        }
        return nil
    }

    private static func htmlItems(_ html: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "<li[^>]*>(.*?)</li>", options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }
        let range = NSRange(html.startIndex..., in: html)
        return regex.matches(in: html, range: range).compactMap { match in
            Range(match.range(at: 1), in: html).map { decodeEntities(stripTags(String(html[$0]))) }
        }
    }

    private static func clean(_ item: String) -> String {
        var text = item
        text = keepingOnlyLinkText(text)
        text = removingTrailingIssueAndCommitReferences(text)
        text = removingLeadingBoldScope(text)
        text = text.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
        text = replacing(#"\s+"#, in: text, with: " ").trimmingCharacters(in: .whitespaces)
        guard let first = text.first else {
            return text
        }
        return first.uppercased() + text.dropFirst()
    }

    private static let markdownLinkCapturingItsText = #"\[([^\]]*)\]\([^)]*\)"#
    private static let releasePleaseIssueAndCommitSuffix = #"(\s*\((#\d+|[0-9a-f]{7,40})(,\s*(#\d+|[0-9a-f]{7,40}))*\))+\s*$"#
    private static let leadingBoldScope = #"^\*\*[^*]+:\*\*\s*"#

    private static func keepingOnlyLinkText(_ text: String) -> String {
        replacing(markdownLinkCapturingItsText, in: text, with: "$1")
    }

    private static func removingTrailingIssueAndCommitReferences(_ text: String) -> String {
        replacing(releasePleaseIssueAndCommitSuffix, in: text, with: "")
    }

    private static func removingLeadingBoldScope(_ text: String) -> String {
        replacing(leadingBoldScope, in: text, with: "")
    }

    private static func stripTags(_ html: String) -> String {
        replacing("<[^>]+>", in: html, with: "")
    }

    private static func decodeEntities(_ text: String) -> String {
        let entities = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'", "&nbsp;": " "]
        return entities.reduce(text) { $0.replacingOccurrences(of: $1.key, with: $1.value) }
    }

    private static func replacing(_ pattern: String, in text: String, with template: String) -> String {
        text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
    }
}
