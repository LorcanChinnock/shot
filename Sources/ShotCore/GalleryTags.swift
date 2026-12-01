import Foundation

public struct GalleryQuery: Equatable, Sendable {
    public let text: String
    public let tags: [String]

    public init(_ query: String) {
        var words: [String] = []
        var tags: [String] = []
        var index = query.startIndex
        while index < query.endIndex {
            guard !query[index].isWhitespace else {
                index = query.index(after: index)
                continue
            }
            let start = index
            if query[start...].prefix(4).lowercased() == "tag:" {
                index = query.index(start, offsetBy: 4)
                var name = ""
                if index < query.endIndex, query[index] == "\"" {
                    index = query.index(after: index)
                    while index < query.endIndex, query[index] != "\"" {
                        name.append(query[index])
                        index = query.index(after: index)
                    }
                    if index < query.endIndex {
                        index = query.index(after: index)
                    }
                } else {
                    while index < query.endIndex, !query[index].isWhitespace {
                        name.append(query[index])
                        index = query.index(after: index)
                    }
                }
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    tags.append(trimmed)
                }
            } else {
                while index < query.endIndex, !query[index].isWhitespace {
                    index = query.index(after: index)
                }
                words.append(String(query[start..<index]))
            }
        }
        text = words.joined(separator: " ")
        self.tags = tags
    }
}

public enum GalleryTags {
    public enum Coverage: Equatable, Sendable {
        case none, some, all
    }

    public static func tags(of url: URL) -> [String] {
        var url = url
        url.removeCachedResourceValue(forKey: .tagNamesKey)
        return (try? url.resourceValues(forKeys: [.tagNamesKey]).tagNames) ?? []
    }

    public static func setTags(_ tags: [String], of url: URL) throws {
        try (url as NSURL).setResourceValue(tags, forKey: .tagNamesKey)
    }

    public static func has(_ tags: [String], _ tag: String) -> Bool {
        tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
    }

    public static func has(_ tags: [String], all required: [String]) -> Bool {
        required.allSatisfy { has(tags, $0) }
    }

    public static func all(_ tagsOf: [URL: [String]]) -> [String] {
        var seen: Set<String> = []
        var names: [String] = []
        for tags in tagsOf.values {
            for tag in tags where seen.insert(tag.lowercased()).inserted {
                names.append(tag)
            }
        }
        return names.sorted { a, b in
            let order = a.localizedStandardCompare(b)
            return order == .orderedSame ? a < b : order == .orderedAscending
        }
    }

    public static func coverage(of tag: String, on files: [URL], tagsOf: [URL: [String]]) -> Coverage {
        let count = files.filter { has(tagsOf[$0] ?? [], tag) }.count
        return count == 0 ? .none : count == files.count ? .all : .some
    }

    public static func adding(_ tag: String, to tags: [String]) -> [String] {
        has(tags, tag) ? tags : tags + [tag]
    }

    public static func removing(_ tag: String, from tags: [String]) -> [String] {
        tags.filter { $0.caseInsensitiveCompare(tag) != .orderedSame }
    }

    public static func tagName(_ typed: String) -> String? {
        let name = typed.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    public static func renaming(_ old: String, to new: String, in tags: [String]) -> [String] {
        guard has(tags, old) else {
            return tags
        }
        let others = removing(old, from: tags)
        return has(others, new) ? others : tags.map { $0.caseInsensitiveCompare(old) == .orderedSame ? new : $0 }
    }

    public static func renaming(_ old: String, to new: String?, tagsOf: [URL: [String]]) -> [URL: [String]] {
        var changed: [URL: [String]] = [:]
        for (file, tags) in tagsOf where has(tags, old) {
            let next = new.map { renaming(old, to: $0, in: tags) } ?? removing(old, from: tags)
            if next != tags {
                changed[file] = next
            }
        }
        return changed
    }

    public static func toggling(_ tag: String, on files: [URL], tagsOf: [URL: [String]]) -> [URL: [String]] {
        let remove = coverage(of: tag, on: files, tagsOf: tagsOf) == .all
        var changed: [URL: [String]] = [:]
        for file in files {
            let current = tagsOf[file] ?? []
            let next = remove ? removing(tag, from: current) : adding(tag, to: current)
            if next != current {
                changed[file] = next
            }
        }
        return changed
    }
}
