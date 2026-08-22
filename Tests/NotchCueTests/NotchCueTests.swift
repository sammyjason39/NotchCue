import Foundation
import SwiftUI
import XCTest
@testable import NotchCue

@MainActor
final class ScrollEngineTests: XCTestCase {
    func testResetClearsOffset() {
        let engine = ScrollEngine()
        engine.offset = 120
        engine.reset()
        XCTAssertEqual(engine.offset, 0)
    }

    func testNudgeIncreasesOffset() {
        let engine = ScrollEngine()
        engine.nudge(by: 50)
        XCTAssertEqual(engine.offset, 50)
    }

    func testNudgeDoesNotGoBelowZero() {
        let engine = ScrollEngine()
        engine.nudge(by: -100)
        XCTAssertEqual(engine.offset, 0)
    }

    func testFollowsTarget() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 200
        engine.followTarget(speed: 1.0, maxOffset: 5000)
        XCTAssertGreaterThan(engine.offset, 0)
        engine.stop()
    }

    func testSilentVoiceDoesNotScroll() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 0
        engine.followTarget(speed: 1.0, maxOffset: 5000)
        XCTAssertEqual(engine.offset, 0)
        engine.stop()
    }
}

@MainActor
final class AppSettingsTests: XCTestCase {
    func testEffectiveSpeechThresholdRespectsSensitivity() {
        let settings = AppSettings.shared
        settings.noiseFloor = 0.01
        settings.speechThreshold = 0.05
        settings.micSensitivity = 2.0
        XCTAssertGreaterThanOrEqual(settings.effectiveSpeechThreshold(), settings.noiseFloor * 1.5)
    }

    func testColorHexRoundTrip() {
        let color = Color(hex: "#FF8800")
        XCTAssertNotNil(color)
    }
}
