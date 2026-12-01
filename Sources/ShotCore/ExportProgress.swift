import AVFoundation
import Foundation
import Synchronization

public enum ExportProgress {
    public static func stage(_ progress: @escaping @Sendable (Double) -> Void, from start: Double, to end: Double) -> @Sendable (Double) -> Void {
        { fraction in
            progress(start + (end - start) * min(max(fraction, 0), 1))
        }
    }

    public static func message(for error: any Error) -> String {
        let error = error as NSError
        let description = error.localizedDescription
        guard error.domain == AVFoundationErrorDomain, let reason = error.localizedFailureReason, !reason.isEmpty, reason != description else {
            return description
        }
        return "\(description). \(reason)"
    }

    public static func diagnosis(of error: any Error) -> String {
        var parts: [String] = []
        var next: NSError? = error as NSError
        while let current = next, parts.count < 4 {
            parts.append("\(current.domain) \(current.code)")
            next = current.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return parts.joined(separator: " ← ")
    }
}

struct GIFFrameFill<Image> {
    private var held: Image?
    private var leadingDelay = 0.0
    private(set) var skipped = 0
    private(set) var written = 0
    private(set) var lastError: (any Error)?

    mutating func next(_ decoded: Result<Image, any Error>, delay: Double) -> (image: Image, delay: Double)? {
        switch decoded {
        case let .success(image):
            held = image
            defer { leadingDelay = 0 }
            written += 1
            return (image, delay + leadingDelay)
        case let .failure(error):
            skipped += 1
            lastError = error
            guard let held else {
                leadingDelay += delay
                return nil
            }
            written += 1
            return (held, delay)
        }
    }
}

extension AVAssetExportSession {
    func export(to url: URL, as fileType: AVFileType, progress: @escaping @Sendable (Double) -> Void) async throws {
        let watch = ExportWatch(self)
        let watcher = Task {
            for await state in watch.session.states(updateInterval: 0.1) {
                guard case let .exporting(current) = state else {
                    continue
                }
                let fraction = current.fractionCompleted
                watch.finished.withLock { done in
                    if !done { progress(fraction) }
                }
            }
        }
        defer { watcher.cancel() }
        try await export(to: url, as: fileType)
        watch.finished.withLock { $0 = true }
        progress(1)
    }
}

private final class ExportWatch: @unchecked Sendable {
    let session: AVAssetExportSession
    let finished = Mutex(false)

    init(_ session: AVAssetExportSession) {
        self.session = session
    }
}
