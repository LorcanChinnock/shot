import AppKit
import ShotCore

extension EditorShareAction {
    var service: NSSharingService.Name? {
        switch self {
        case .airDrop: .sendViaAirDrop
        case .messages: .composeMessage
        case .email: .composeEmail
        case .more, .copyPath, .saveAs, .showInFinder, .pin: nil
        }
    }
}

@MainActor
final class ImageSharer: NSObject, NSSharingServiceDelegate, @preconcurrency NSSharingServicePickerDelegate {
    private weak var anchor: NSView?
    private var service: NSSharingService?
    private var picker: NSSharingServicePicker?

    static func canUse(_ name: NSSharingService.Name?, for file: URL) -> Bool {
        guard let name else {
            return true
        }
        return NSSharingService(named: name)?.canPerform(withItems: [file]) ?? false
    }

    func share(_ file: URL, with name: NSSharingService.Name?, from anchor: NSView) {
        self.anchor = anchor
        guard let name else {
            let picker = NSSharingServicePicker(items: [file])
            picker.delegate = self
            self.picker = picker
            picker.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
            return
        }
        guard let service = NSSharingService(named: name), service.canPerform(withItems: [file]) else {
            Toast.error("Couldn't share the image")
            return
        }
        service.delegate = self
        self.service = service
        service.perform(withItems: [file])
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, delegateFor sharingService: NSSharingService) -> (any NSSharingServiceDelegate)? {
        self
    }

    func sharingService(_ sharingService: NSSharingService, sourceWindowForShareItems items: [Any], sharingContentScope: UnsafeMutablePointer<NSSharingService.SharingContentScope>) -> NSWindow? {
        anchor?.window
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: any Error) {
        if (error as? CocoaError)?.code != .userCancelled {
            Toast.error("Couldn't share the image")
        }
    }
}
