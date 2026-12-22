import Cocoa
import WebKit

let arguments = CommandLine.arguments
guard arguments.count >= 2, let url = URL(string: arguments[1]) else {
    print("usage: webkit <url> [width] [height] [seconds]")
    exit(2)
}
let width = Double(arguments.count > 2 ? arguments[2] : "1440") ?? 1440
let height = Double(arguments.count > 3 ? arguments[3] : "900") ?? 900
let seconds = Double(arguments.count > 4 ? arguments[4] : "5") ?? 5

let measure = """
(() => {
  const nav = performance.getEntriesByType('navigation')[0];
  const resources = performance.getEntriesByType('resource');
  const bytes = resources.reduce((sum, r) => sum + (r.transferSize || r.encodedBodySize || 0), nav.transferSize || nav.encodedBodySize || 0);
  const hosts = [...new Set(resources.map((r) => new URL(r.name).host))];
  const videos = [...document.querySelectorAll('video')].map((v) => (v.currentSrc || '').split('/').pop() + (v.paused ? ' paused' : ' playing'));
  return JSON.stringify({ kb: Math.round(bytes / 1024), requests: resources.length + 1, hosts, videos, overflow: document.documentElement.scrollWidth - innerWidth, viewport: innerWidth + 'x' + innerHeight });
})()
"""

final class Delegate: NSObject, WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            webView.evaluateJavaScript(measure) { result, error in
                print(result ?? error ?? "no result")
                exit(0)
            }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let configuration = WKWebViewConfiguration()
configuration.mediaTypesRequiringUserActionForPlayback = []
configuration.websiteDataStore = .nonPersistent()
let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.borderless], backing: .buffered, defer: false)
window.alphaValue = 0
let view = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: height), configuration: configuration)
let delegate = Delegate()
view.navigationDelegate = delegate
window.contentView = view
window.orderBack(nil)
view.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData))
app.run()
