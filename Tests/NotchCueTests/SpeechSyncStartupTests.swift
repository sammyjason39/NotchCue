import Foundation
import XCTest
@testable import NotchCue

/// `start()` must tell the caller whether Speech Sync actually began so the app
/// never claims the prompter is voice-driven when recognition cannot start.
/// In a test process speech recognition is not authorized, which exercises the
/// denied path deterministically (no permission prompt is triggered).
@MainActor
final class SpeechSyncStartupTests: XCTestCase {

    func testStartWithoutAuthorizationReportsFailure() {
        let service = SpeechSyncService()
        let started = service.start()

        XCTAssertFalse(started, "start() must report failure when speech is not authorized")
        XCTAssertFalse(service.isActive, "isActive must reset to false when recognition cannot start")
        XCTAssertEqual(service.recognitionState, .denied,
                       "unauthorized startup must surface the denied state")
        XCTAssertNotNil(service.errorMessage, "a failed start must leave a user-facing reason")
    }

    func testStopResetsToIdle() {
        let service = SpeechSyncService()
        _ = service.start()
        service.stop()

        XCTAssertFalse(service.isActive)
        XCTAssertEqual(service.recognitionState, .idle,
                       "stopping returns the recognizer to idle regardless of prior state")
    }
}
