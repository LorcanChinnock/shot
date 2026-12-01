import AppKit
import Observation

@MainActor
@Observable
final class SystemScroller {
    static let shared = SystemScroller()

    let width = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)
    private(set) var overlays = NSScroller.preferredScrollerStyle == .overlay
    @ObservationIgnored private var observer: NSObjectProtocol?

    var overlayRoom: CGFloat {
        overlays ? width : 0
    }

    private init() {
        observer = NotificationCenter.default.addObserver(forName: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.overlays = NSScroller.preferredScrollerStyle == .overlay }
        }
    }
}
