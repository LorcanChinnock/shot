import AppKit
import ShotCore
import SwiftUI

final class ClosureMenuItem: NSMenuItem {
    private var handler: () -> Void = {}

    convenience init(_ title: String, isEnabled: Bool = true, handler: @escaping () -> Void) {
        self.init(title: title, action: #selector(run), keyEquivalent: "")
        self.handler = handler
        self.isEnabled = isEnabled
        target = self
    }

    @objc private func run() {
        handler()
    }
}

extension NSMenu {
    static func editor(_ groups: [[EditorMenuItem]], perform: @escaping (EditorMenuCommand) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.allowsContextMenuPlugIns = false
        for group in groups {
            menu.addGroup(group.map { item in
                let command = item.command
                guard command.submenu.isEmpty else {
                    let parent = NSMenuItem(title: command.title, action: nil, keyEquivalent: "")
                    parent.submenu = .editor([command.submenu.map { EditorMenuItem($0) }], perform: perform)
                    return parent
                }
                return ClosureMenuItem(command.title, isEnabled: item.isEnabled) { perform(command) }
            })
        }
        return menu
    }

    func addGroup(_ group: [NSMenuItem]) {
        guard !group.isEmpty else {
            return
        }
        if numberOfItems > 0 {
            addItem(.separator())
        }
        group.forEach(addItem)
    }
}

struct EditorMenuContent: View {
    let groups: [[EditorMenuItem]]
    let perform: (EditorMenuCommand) -> Void

    var body: some View {
        ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
            if index > 0 {
                Divider()
            }
            ForEach(group, id: \.command) { item in
                if item.command.submenu.isEmpty {
                    Button(item.command.title) { perform(item.command) }
                        .disabled(!item.isEnabled)
                } else {
                    Menu(item.command.title) {
                        ForEach(item.command.submenu, id: \.self) { child in
                            Button(child.title) { perform(child) }
                        }
                    }
                }
            }
        }
    }
}

extension NSEvent {
    var isContextClick: Bool {
        type == .rightMouseDown || (type == .leftMouseDown && modifierFlags.contains(.control))
    }
}

struct RightClickMenu: NSViewRepresentable {
    let menu: (CGPoint) -> NSMenu?

    func makeNSView(context: Context) -> CatcherView {
        CatcherView()
    }

    func updateNSView(_ view: CatcherView, context: Context) {
        view.provider = menu
    }

    final class CatcherView: NSView {
        var provider: (CGPoint) -> NSMenu? = { _ in nil }

        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? {
            NSApp.currentEvent?.isContextClick == true ? super.hitTest(point) : nil
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            provider(convert(event.locationInWindow, from: nil))
        }
    }
}
