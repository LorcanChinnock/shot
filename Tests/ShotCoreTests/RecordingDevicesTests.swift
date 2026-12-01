import Foundation
import Testing
@testable import ShotCore

private func prefs(microphone: Bool, camera: Bool) -> Preferences {
    let store = UserDefaults(suiteName: "RecordingDevicesTests-\(UUID().uuidString)")!
    store.set(microphone, forKey: PreferenceKey.recordMicrophone)
    store.set(camera, forKey: PreferenceKey.recordCamera)
    return Preferences(store: store)
}

@Test func recordingDevicesStartFromSettings() {
    #expect(RecordingDevices(prefs: prefs(microphone: true, camera: false)) == RecordingDevices(microphone: true, camera: false))
    #expect(RecordingDevices(prefs: prefs(microphone: false, camera: true)) == RecordingDevices(microphone: false, camera: true))
}

@Test func flippingForOneRecordingLeavesSettingsAlone() {
    let settings = prefs(microphone: false, camera: false)
    var devices = RecordingDevices(prefs: settings)
    devices[.microphone] = true
    devices[.camera] = true
    #expect(devices == RecordingDevices(microphone: true, camera: true))
    #expect(!settings.recordMicrophone)
    #expect(!settings.recordCamera)
}

@Test func aWindowRecordingHasNoCamera() {
    let devices = RecordingDevices(microphone: true, camera: true)
    #expect(!RecordingDevices.offers(.camera, for: .window))
    #expect(!devices.isOn(.camera, for: .window))
    #expect(devices.isOn(.camera, for: .area))
    #expect(devices.isOn(.camera, for: .screen))
    #expect(devices.isOn(.microphone, for: .window))
}

@Test func theCameraChoiceComesBackWhenLeavingWindowMode() {
    var devices = RecordingDevices(microphone: false, camera: true)
    #expect(!devices.isOn(.camera, for: .window))
    devices[.microphone] = true
    #expect(devices.isOn(.camera, for: .area))
}

@Test func turningOnAsksOnlyWhenAccessIsNotDecided() {
    let off = RecordingDevices(microphone: false, camera: false)
    #expect(off.flip(.microphone, for: .area, access: .granted) == .turnOn)
    #expect(off.flip(.microphone, for: .area, access: .undetermined) == .ask)
    #expect(off.flip(.camera, for: .screen, access: .blocked) == .blocked)
}

@Test func turningOffNeverNeedsAccess() {
    let on = RecordingDevices(microphone: true, camera: true)
    #expect(on.flip(.microphone, for: .area, access: .blocked) == .turnOff)
    #expect(on.flip(.camera, for: .area, access: .undetermined) == .turnOff)
}

@Test func theCameraHintShowsOnlyWhileTheBubbleWillAppear() {
    let devices = RecordingDevices(microphone: false, camera: true)
    #expect(devices.hintsCameraPlacement(for: .area))
    #expect(!devices.hintsCameraPlacement(for: .window))
    #expect(!RecordingDevices(microphone: true, camera: false).hintsCameraPlacement(for: .area))
}
