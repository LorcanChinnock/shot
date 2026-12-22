import Cocoa

let seconds = Double(CommandLine.arguments.dropFirst().first ?? "600") ?? 600
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
for screen in NSScreen.screens {
    let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    window.backgroundColor = NSColor(srgbRed: 0.47, green: 0.46, blue: 0.44, alpha: 1)
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    window.ignoresMouseEvents = true
    window.title = "Studio backdrop"
    window.orderFrontRegardless()
}
DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { exit(0) }
app.run()
