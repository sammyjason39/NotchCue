import Foundation
import XCTest
@testable import NotchCue

/// The start/permission/fallback decision is pure logic extracted from
/// `AppState` so it can be tested without microphone or Speech Recognition
/// entitlements (which a test process cannot grant). These cover the finding
/// directly: Manual mode needs no permission, and Voice mode degrades to manual
/// instead of blocking the prompter when capture/recognition is unavailable.
final class PrompterStartPlanTests: XCTestCase {

    // MARK: requiresVoiceCapture

    func testManualModeRequiresNoVoiceCapture() {
        XCTAssertFalse(
            PrompterStartPlan.requiresVoiceCapture(scrollMode: .manual),
            "Manual scrolling must never require microphone or speech permission"
        )
    }

    func testVoiceModeRequiresVoiceCapture() {
        XCTAssertTrue(PrompterStartPlan.requiresVoiceCapture(scrollMode: .voice))
    }

    // MARK: voiceSyncUnavailable

    func testManualModeIsNeverVoiceDriven() {
        // Even if capture happens to be available, manual mode is manual.
        XCTAssertFalse(PrompterStartPlan.voiceSyncUnavailable(
            scrollMode: .manual,
            microphoneCapturing: true,
            speechRecognitionStarted: true
        ))
        XCTAssertFalse(PrompterStartPlan.voiceSyncUnavailable(
            scrollMode: .manual,
            microphoneCapturing: false,
            speechRecognitionStarted: false
        ))
    }

    func testVoiceModeAvailableOnlyWhenMicAndRecognitionBothStart() {
        XCTAssertFalse(
            PrompterStartPlan.voiceSyncUnavailable(
                scrollMode: .voice,
                microphoneCapturing: true,
                speechRecognitionStarted: true
            ),
            "Speech Sync drives the prompter only when both mic and recognition are live"
        )
    }

    func testVoiceModeFallsBackWhenMicrophoneNotCapturing() {
        XCTAssertTrue(
            PrompterStartPlan.voiceSyncUnavailable(
                scrollMode: .voice,
                microphoneCapturing: false,
                speechRecognitionStarted: false
            ),
            "Without microphone capture there is no audio to recognize — fall back to manual"
        )
    }

    func testVoiceModeFallsBackWhenRecognitionDidNotStart() {
        XCTAssertTrue(
            PrompterStartPlan.voiceSyncUnavailable(
                scrollMode: .voice,
                microphoneCapturing: true,
                speechRecognitionStarted: false
            ),
            "A denied/unavailable recognizer must fall back to manual, not block the prompter"
        )
    }

    // MARK: statusMessage

    func testManualStatusIsPlainRunning() {
        let message = PrompterStartPlan.statusMessage(
            scrollMode: .manual,
            voiceSyncUnavailable: false,
            speechErrorMessage: nil,
            microphoneErrorMessage: nil
        )
        XCTAssertEqual(message, "Prompter running")
    }

    func testVoiceAvailableStatusGuidesReadAloud() {
        let message = PrompterStartPlan.statusMessage(
            scrollMode: .voice,
            voiceSyncUnavailable: false,
            speechErrorMessage: nil,
            microphoneErrorMessage: nil
        )
        XCTAssertTrue(message.localizedCaseInsensitiveContains("Read aloud"))
    }

    func testFallbackStatusPrefersSpeechReasonAndKeepsManualHint() {
        let message = PrompterStartPlan.statusMessage(
            scrollMode: .voice,
            voiceSyncUnavailable: true,
            speechErrorMessage: "Speech recognition denied.",
            microphoneErrorMessage: "Microphone access denied."
        )
        XCTAssertTrue(message.hasPrefix("Speech recognition denied."),
                      "the speech reason wins when both are present")
        XCTAssertTrue(message.contains(PrompterStartPlan.manualControlsHint),
                      "the manual controls hint must always be appended on fallback")
    }

    func testFallbackStatusUsesMicrophoneReasonWhenSpeechReasonMissing() {
        let message = PrompterStartPlan.statusMessage(
            scrollMode: .voice,
            voiceSyncUnavailable: true,
            speechErrorMessage: nil,
            microphoneErrorMessage: "Microphone access denied."
        )
        XCTAssertTrue(message.hasPrefix("Microphone access denied."))
        XCTAssertTrue(message.contains(PrompterStartPlan.manualControlsHint))
    }

    func testFallbackStatusHasGenericReasonWhenNoneProvided() {
        let message = PrompterStartPlan.statusMessage(
            scrollMode: .voice,
            voiceSyncUnavailable: true,
            speechErrorMessage: "   ",
            microphoneErrorMessage: nil
        )
        XCTAssertTrue(message.hasPrefix("Speech recognition unavailable"),
                      "a blank error string must not produce a dangling status line")
        XCTAssertTrue(message.contains(PrompterStartPlan.manualControlsHint))
    }
}
