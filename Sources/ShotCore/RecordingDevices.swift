import Foundation

public enum RecordingDevice: Sendable {
    case microphone, camera
}

public enum MediaAccess: Equatable, Sendable {
    case granted, undetermined, blocked
}

public struct RecordingDevices: Equatable, Sendable {
    public var microphone: Bool
    public var camera: Bool

    public init(microphone: Bool, camera: Bool) {
        self.microphone = microphone
        self.camera = camera
    }

    public init(prefs: Preferences) {
        self.init(microphone: prefs.recordMicrophone, camera: prefs.recordCamera)
    }

    public enum Flip: Equatable, Sendable {
        case turnOff, turnOn, ask, blocked
    }

    public static func offers(_ device: RecordingDevice, for target: CaptureTarget) -> Bool {
        device == .microphone || target != .window
    }

    public func isOn(_ device: RecordingDevice, for target: CaptureTarget) -> Bool {
        guard Self.offers(device, for: target) else {
            return false
        }
        return self[device]
    }

    public func flip(_ device: RecordingDevice, for target: CaptureTarget, access: MediaAccess) -> Flip {
        if isOn(device, for: target) {
            return .turnOff
        }
        switch access {
        case .granted: return .turnOn
        case .undetermined: return .ask
        case .blocked: return .blocked
        }
    }

    public func hintsCameraPlacement(for target: CaptureTarget) -> Bool {
        isOn(.camera, for: target)
    }

    public subscript(device: RecordingDevice) -> Bool {
        get {
            device == .microphone ? microphone : camera
        }
        set {
            switch device {
            case .microphone: microphone = newValue
            case .camera: camera = newValue
            }
        }
    }
}
