import AppKit
import ShotCore

@MainActor
final class ClickLog {
    struct Page {
        let rect: CGRect
        let outputSize: CGSize?
    }

    private let elapsed: @MainActor () -> TimeInterval?
    private let page: @MainActor () -> Page?
    private var monitor: Any?
    private(set) var clicks: [RecordedClick] = []

    init(elapsed: @escaping @MainActor () -> TimeInterval?, page: @escaping @MainActor () -> Page?) {
        self.elapsed = elapsed
        self.page = page
    }

    func start() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        monitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            MainActor.assumeIsolated { self?.clicked() }
        }
    }

    func stop() -> [RecordedClick] {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        return clicks
    }

    private func clicked() {
        guard let time = elapsed(), let page = page(),
              let position = RecordedClicks.position(of: NSEvent.mouseLocation, inPage: page.rect, outputSize: page.outputSize) else {
            return
        }
        clicks.append(RecordedClick(time: time, x: position.x, y: position.y))
    }
}
