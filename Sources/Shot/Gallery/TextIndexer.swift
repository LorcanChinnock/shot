import Foundation
import os
import ShotCore

private let log = Logger.shot("text-index")

@MainActor
final class TextIndexer {
    static let shared = TextIndexer()

    nonisolated static let store = TextIndexStore(bundleID: Bundle.main.bundleIdentifier ?? "com.lorcanwashere.Shot.dev")

    var onTexts: (([URL: String]) -> Void)? {
        didSet {
            if onTexts == nil {
                stop()
            }
        }
    }

    private var folder: URL?
    private var readTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var rerun = false

    func read(folder: URL) {
        guard onTexts != nil else {
            return
        }
        self.folder = folder
        guard readTask == nil else {
            rerun = true
            return
        }
        rerun = false
        loadTexts()
        let work = Task.detached(priority: .utility) {
            try await Self.store.update(folder: folder) {
                Task { @MainActor in TextIndexer.shared.loadTexts() }
            }
        }
        readTask = Task {
            do {
                _ = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
            } catch is CancellationError {
                return
            } catch {
                log.error("Reading screenshots' text stopped: \(error.localizedDescription)")
            }
            guard !Task.isCancelled else {
                return
            }
            readTask = nil
            if rerun, let folder = self.folder {
                read(folder: folder)
            }
        }
    }

    func stop() {
        readTask?.cancel()
        readTask = nil
        loadTask?.cancel()
        rerun = false
    }

    private func loadTexts() {
        guard let folder, onTexts != nil else {
            return
        }
        loadTask?.cancel()
        loadTask = Task {
            let texts = await Task.detached(priority: .utility) {
                let items = Gallery.items(in: folder).filter { $0.kind == .image }
                let folded = Self.store.load().folded(items.map(\.textFile))
                var texts: [URL: String] = [:]
                for item in items {
                    texts[item.url] = folded[item.url.path]
                }
                return texts
            }.value
            if !Task.isCancelled {
                onTexts?(texts)
            }
        }
    }
}
