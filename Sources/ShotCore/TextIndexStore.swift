import Foundation
import os

private let log = Logger.shot("text-index")

public struct TextIndexStore: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public init(bundleID: String) {
        self.init(url: URL.applicationSupportDirectory.appendingPathComponent(bundleID, isDirectory: true).appendingPathComponent("text-index.json"))
    }

    public func load() -> TextIndex {
        TextIndex.decoded(try? Data(contentsOf: url))
    }

    public func save(_ index: TextIndex) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try index.encoded().write(to: url, options: .atomic)
    }

    @discardableResult
    public func update(folder: URL, saveEvery: Int = 10, saved: @Sendable () -> Void = {}) async throws -> Int {
        var index = load()
        let before = index
        let files = Gallery.items(in: folder).filter { $0.kind == .image }.map(\.textFile)
        let unread = index.reconcile(folder: folder.path, files: files)
        if index != before {
            try save(index)
            saved()
        }
        for (count, file) in unread.enumerated() {
            try Task.checkCancellation()
            let url = URL(fileURLWithPath: file.path)
            do {
                index.set(try await TextRecognizer.recognize(fileAt: url)?.string ?? "", for: file)
            } catch {
                try Task.checkCancellation()
                log.error("Couldn't read the text in \(url.lastPathComponent): \(error.localizedDescription)")
                index.set("", for: file)
            }
            if (count + 1) % saveEvery == 0 || count == unread.count - 1 {
                try save(index)
                saved()
            }
        }
        return unread.count
    }
}
