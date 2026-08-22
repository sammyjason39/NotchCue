import CoreAudio
import Foundation
import XCTest
@testable import NotchCue

/// The pure UID→device-id resolution that backs microphone selection. The Core
/// Audio enumeration itself isn't exercised here (it needs the audio HAL); this
/// pins the selection logic that decides which device, if any, to bind.
final class AudioInputDeviceResolutionTests: XCTestCase {

    private let devices = [
        AudioInputDevice(id: 41, uid: "BuiltInMicrophoneDevice", name: "MacBook Pro Microphone"),
        AudioInputDevice(id: 73, uid: "com.example.usb-mic:1", name: "USB Studio Mic"),
    ]

    func testResolvesKnownUIDToDeviceID() {
        XCTAssertEqual(AudioInputDevices.deviceID(forUID: "com.example.usb-mic:1", in: devices), 73)
    }

    func testEmptyUIDMeansSystemDefault() {
        XCTAssertNil(AudioInputDevices.deviceID(forUID: "", in: devices),
                     "empty UID resolves to nil so the engine follows the system default")
    }

    func testUnknownUIDDoesNotResolve() {
        XCTAssertNil(AudioInputDevices.deviceID(forUID: "not-connected", in: devices),
                     "an unplugged device must not resolve, so we fall back to default")
    }

    func testResolutionIsExactNotPrefix() {
        XCTAssertNil(AudioInputDevices.deviceID(forUID: "com.example.usb-mic", in: devices),
                     "UID match must be exact, not a prefix")
    }
}

@MainActor
final class MicrophoneSelectionSettingsTests: XCTestCase {

    func testSelectedInputDeviceUIDPersistsAndDefaultsToEmpty() {
        let settings = AppSettings.shared
        let original = settings.selectedInputDeviceUID
        defer { settings.selectedInputDeviceUID = original }

        settings.selectedInputDeviceUID = "com.example.usb-mic:1"
        XCTAssertEqual(
            UserDefaults.standard.string(forKey: "selectedInputDeviceUID"),
            "com.example.usb-mic:1",
            "selected device UID must persist for the next launch"
        )

        settings.selectedInputDeviceUID = ""
        XCTAssertEqual(settings.selectedInputDeviceUID, "",
                       "empty string is the system-default sentinel")
    }
}
