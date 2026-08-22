import Foundation
import XCTest
@testable import NotchCue

/// Persistence of the Phase 4 settings, following the save/restore pattern of
/// the existing settings tests so the shared singleton isn't left mutated.
@MainActor
final class ReleaseSettingsPersistenceTests: XCTestCase {

    func testNewSettingsRoundTripThroughUserDefaults() {
        let settings = AppSettings.shared
        let originalMirrorH = settings.mirrorHorizontal
        let originalMirrorV = settings.mirrorVertical
        let originalPresentation = settings.presentationMode
        let originalDisplay = settings.selectedDisplayNumber
        defer {
            settings.mirrorHorizontal = originalMirrorH
            settings.mirrorVertical = originalMirrorV
            settings.presentationMode = originalPresentation
            settings.selectedDisplayNumber = originalDisplay
        }

        settings.mirrorHorizontal = true
        settings.mirrorVertical = true
        settings.presentationMode = true
        settings.selectedDisplayNumber = 42

        XCTAssertTrue(UserDefaults.standard.bool(forKey: "mirrorHorizontal"))
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "mirrorVertical"))
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "presentationMode"))
        XCTAssertEqual(UserDefaults.standard.integer(forKey: "selectedDisplayNumber"), 42)
    }
}

/// Mirroring is a hardware-teleprompter (floating) concern; the notch view must
/// never mirror even when the toggle is on.
@MainActor
final class MirrorGatingTests: XCTestCase {

    func testMirrorAppliesOnlyInFloatingMode() {
        let settings = AppSettings.shared
        let originalMode = settings.displayMode
        let originalMirrorH = settings.mirrorHorizontal
        let originalMirrorV = settings.mirrorVertical
        defer {
            settings.displayMode = originalMode
            settings.mirrorHorizontal = originalMirrorH
            settings.mirrorVertical = originalMirrorV
        }

        settings.mirrorHorizontal = true
        settings.mirrorVertical = true

        settings.displayMode = .floating
        XCTAssertTrue(settings.effectiveMirrorHorizontal)
        XCTAssertTrue(settings.effectiveMirrorVertical)

        settings.displayMode = .notch
        XCTAssertFalse(settings.effectiveMirrorHorizontal, "notch view is never mirrored")
        XCTAssertFalse(settings.effectiveMirrorVertical, "notch view is never flipped")
    }

    func testMirrorOffMeansNoTransformEvenFloating() {
        let settings = AppSettings.shared
        let originalMode = settings.displayMode
        let originalMirrorH = settings.mirrorHorizontal
        let originalMirrorV = settings.mirrorVertical
        defer {
            settings.displayMode = originalMode
            settings.mirrorHorizontal = originalMirrorH
            settings.mirrorVertical = originalMirrorV
        }

        settings.displayMode = .floating
        settings.mirrorHorizontal = false
        settings.mirrorVertical = false
        XCTAssertFalse(settings.effectiveMirrorHorizontal)
        XCTAssertFalse(settings.effectiveMirrorVertical)
    }
}

/// Pure display-selection resolution: the automatic sentinel and unplugged
/// displays both fall back to the main screen.
final class DisplaySelectionTests: XCTestCase {

    private let available = [
        DisplayOption(id: 1, name: "Built-in Retina Display"),
        DisplayOption(id: 7, name: "Studio Display"),
    ]

    func testAutomaticResolvesToNil() {
        XCTAssertNil(DisplaySelection.resolve(selected: DisplaySelection.automaticID, available: available))
        XCTAssertNil(DisplaySelection.resolve(selected: 0, available: available))
    }

    func testConnectedDisplayResolvesToItself() {
        XCTAssertEqual(DisplaySelection.resolve(selected: 7, available: available), 7)
    }

    func testDisconnectedDisplayFallsBackToNil() {
        XCTAssertNil(DisplaySelection.resolve(selected: 999, available: available),
                     "an unplugged display must fall back so the prompter isn't stranded")
    }
}

/// The privacy self-test copy is centralized and must stay complete and ordered.
final class PrivacySelfTestContentTests: XCTestCase {

    func testStepsAreNonEmptyAndOrdered() {
        let steps = PrivacySelfTest.steps
        XCTAssertFalse(steps.isEmpty)
        let ids = steps.map(\.id)
        XCTAssertEqual(ids, ids.sorted(), "steps must be presented in ascending order")
        XCTAssertEqual(Set(ids).count, ids.count, "step ids must be unique")
        for step in steps {
            XCTAssertFalse(step.title.isEmpty)
            XCTAssertFalse(step.detail.isEmpty)
        }
    }

    func testZoomInstructionsMentionShareScreen() {
        XCTAssertFalse(PrivacySelfTest.zoomInstructions.isEmpty)
        XCTAssertTrue(
            PrivacySelfTest.zoomInstructions.contains { $0.localizedCaseInsensitiveContains("Share Screen") },
            "Zoom guidance must tell the user to start a screen share"
        )
    }

    func testFaceTimeInstructionsMentionSharePlay() {
        XCTAssertFalse(PrivacySelfTest.faceTimeInstructions.isEmpty)
        XCTAssertTrue(
            PrivacySelfTest.faceTimeInstructions.contains { $0.localizedCaseInsensitiveContains("SharePlay") },
            "FaceTime guidance must reference SharePlay screen sharing"
        )
    }

    func testBannerTextIsPresent() {
        XCTAssertFalse(PrivacySelfTest.bannerText.isEmpty)
        XCTAssertTrue(PrivacySelfTest.bannerText.localizedCaseInsensitiveContains("Top Notch"))
    }
}
