import Foundation
import XCTest
@testable import NotchCue

/// Layout mapping is the bridge between alignment (a character index) and the
/// pixel offset the scroll engine targets. If Speech Sync "recognizes" but the
/// page does not move, the fault is usually here.
final class ScriptLayoutMapTests: XCTestCase {

    func testPixelOffsetIsZeroAtStart() {
        let map = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
        XCTAssertEqual(map.pixelOffset(forCharacterIndex: 0, in: "anything"), 0)
    }

    func testPixelOffsetIncreasesWithCharacterIndex() {
        let map = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
        let text = String(repeating: "word ", count: 200)
        var previous: CGFloat = -1
        for index in stride(from: 0, through: 800, by: 80) {
            let offset = map.pixelOffset(forCharacterIndex: index, in: text)
            XCTAssertGreaterThanOrEqual(offset, previous,
                                        "pixel offset must grow as we move deeper into the script")
            previous = offset
        }
    }

    func testScrollOffsetIsClampedAtZeroNearTop() {
        let map = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
        let text = String(repeating: "word ", count: 200)
        XCTAssertEqual(map.scrollOffset(forPhraseStartCharacter: 0, in: text), 0)
        XCTAssertGreaterThanOrEqual(map.scrollOffset(forPhraseStartCharacter: 5, in: text), 0)
    }

    func testScrollOffsetGrowsDeeperIntoScript() {
        let map = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
        let text = String(repeating: "word ", count: 200)
        let near = map.scrollOffset(forPhraseStartCharacter: 100, in: text)
        let far = map.scrollOffset(forPhraseStartCharacter: 600, in: text)
        XCTAssertGreaterThan(far, near)
    }

    func testCharsPerLineHasFloorForNarrowWidth() {
        let map = ScriptLayoutMap(textSize: 48, prompterWidth: 60)
        XCTAssertGreaterThanOrEqual(map.charsPerLine, 14,
                                    "narrow panels must not produce a zero/negative wrap width")
    }

    func testLineHeightScalesWithTextSize() {
        let small = ScriptLayoutMap(textSize: 12, prompterWidth: 420)
        let large = ScriptLayoutMap(textSize: 36, prompterWidth: 420)
        XCTAssertGreaterThan(large.lineHeight, small.lineHeight)
    }
}

@MainActor
final class ScrollEngineBehaviorTests: XCTestCase {

    func testSnapJumpsToTargetImmediately() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 300
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 300)
    }

    func testFollowMovesTowardTargetWithoutOvershoot() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 300
        var previous: CGFloat = 0
        for _ in 0..<6 {
            Thread.sleep(forTimeInterval: 0.02)
            engine.followTarget(speed: 1.0, maxOffset: 5000)
            XCTAssertGreaterThanOrEqual(engine.offset, previous, "offset must not move backwards toward a higher target")
            XCTAssertLessThanOrEqual(engine.offset, 300, "smooth follow must never overshoot the target")
            previous = engine.offset
        }
        XCTAssertGreaterThan(engine.offset, 0)
    }

    func testFollowClampsToMaxOffset() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 10_000
        engine.followTarget(speed: 1.0, maxOffset: 120, snap: true)
        XCTAssertEqual(engine.offset, 120, "target beyond content end must clamp to maxOffset")
    }

    func testFollowDoesNotMoveWhenStopped() {
        let engine = ScrollEngine()
        engine.targetOffset = 300
        engine.followTarget(speed: 1.0, maxOffset: 5000)
        XCTAssertEqual(engine.offset, 0, "a stopped engine must not scroll")
    }

    func testFollowDoesNotMoveWhenPaused() {
        let engine = ScrollEngine()
        engine.start()
        engine.setPaused(true)
        engine.targetOffset = 300
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 0, "a paused engine must hold position")
    }
}

/// Hover pause and click pause are two independent sources. The engine holds if
/// either is active, and releasing one must not override the other.
@MainActor
final class ScrollEnginePauseSourceTests: XCTestCase {

    func testHoverPauseHoldsAndResumesOnLeave() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 300

        engine.setHoverPaused(true)
        XCTAssertTrue(engine.isPaused)
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 0, "hovering must hold position")

        engine.setHoverPaused(false)
        XCTAssertFalse(engine.isPaused, "leaving hover resumes when nothing else paused")
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 300, "resumes to target after hover ends")
    }

    func testLeavingHoverDoesNotOverrideClickPause() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 300

        engine.setClickPaused(true)
        engine.setHoverPaused(true)
        XCTAssertTrue(engine.isPaused)

        // Pointer leaves, but the deliberate click pause must persist.
        engine.setHoverPaused(false)
        XCTAssertTrue(engine.isPaused, "click pause must survive the pointer leaving")
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 0, "still paused by the click source")

        engine.setClickPaused(false)
        XCTAssertFalse(engine.isPaused, "only clearing the click source resumes")
    }

    func testClickPauseHoldsWhileNotHovering() {
        let engine = ScrollEngine()
        engine.start()
        engine.targetOffset = 300
        engine.setClickPaused(true)
        XCTAssertTrue(engine.isPaused)
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 0)
    }

    func testResetClearsBothPauseSources() {
        let engine = ScrollEngine()
        engine.setClickPaused(true)
        engine.setHoverPaused(true)
        engine.reset()
        XCTAssertFalse(engine.isPaused, "reset must clear hover and click pause")
        engine.start()
        engine.targetOffset = 120
        engine.followTarget(speed: 1.0, maxOffset: 5000, snap: true)
        XCTAssertEqual(engine.offset, 120, "a reset engine scrolls freely")
    }

    func testNudgeMovesEvenWhilePausedForManualScrollOverlay() {
        // Trackpad/wheel scrolling routes through `nudge`, which sets the offset
        // directly. Hover-pause holds the auto-follow but the manual nudge must
        // still take effect so a reader can scroll while resting the pointer.
        let engine = ScrollEngine()
        engine.start()
        engine.setHoverPaused(true)
        engine.nudge(by: 45)
        XCTAssertEqual(engine.offset, 45, "manual nudge applies regardless of pause state")
        XCTAssertEqual(engine.targetOffset, 45, "nudge keeps target aligned to manual offset")
    }
}

/// The silence gate that distinguishes a natural speaking pause from a manual
/// click-pause. Time is injected so the behavior is deterministic.
final class ProgressGateTests: XCTestCase {

    func testAdvancingProgressKeepsScrolling() {
        let t0 = Date()
        var gate = ProgressGate(staleAfter: 1.5, now: t0)
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 1, now: t0))
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 2, now: t0.addingTimeInterval(1.0)))
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 3, now: t0.addingTimeInterval(2.5)),
                      "fresh progress resets the stale timer")
    }

    func testWithinStaleWindowStillAdvances() {
        let t0 = Date()
        var gate = ProgressGate(staleAfter: 1.5, now: t0)
        _ = gate.shouldAdvance(wordIndex: 5, now: t0)
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 5, now: t0.addingTimeInterval(1.0)),
                      "a short gap shorter than staleAfter should not pause")
    }

    func testStaleProgressPausesScrolling() {
        let t0 = Date()
        var gate = ProgressGate(staleAfter: 1.5, now: t0)
        _ = gate.shouldAdvance(wordIndex: 5, now: t0)
        XCTAssertFalse(gate.shouldAdvance(wordIndex: 5, now: t0.addingTimeInterval(2.0)),
                       "no progress past staleAfter should hold position")
    }

    func testResumesWhenSpeechContinues() {
        let t0 = Date()
        var gate = ProgressGate(staleAfter: 1.5, now: t0)
        _ = gate.shouldAdvance(wordIndex: 5, now: t0)
        XCTAssertFalse(gate.shouldAdvance(wordIndex: 5, now: t0.addingTimeInterval(2.0)))
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 6, now: t0.addingTimeInterval(2.1)),
                      "the gate must auto-resume the instant alignment advances")
    }

    func testResetClearsStaleTimer() {
        let t0 = Date()
        var gate = ProgressGate(staleAfter: 1.5, now: t0)
        _ = gate.shouldAdvance(wordIndex: 9, now: t0)
        gate.reset(now: t0.addingTimeInterval(10))
        XCTAssertTrue(gate.shouldAdvance(wordIndex: 0, now: t0.addingTimeInterval(10)),
                      "after reset a fresh session starts un-stale")
    }
}

/// End-to-end through the published service: drive transcripts through the same
/// path the live recognizer uses (`applyTranscript`) and assert the observable
/// state the overlay and scroll loop consume.
@MainActor
final class SpeechSyncStateTests: XCTestCase {

    private let fixture = """
    Welcome to the show.
    Today we cover three ideas.
    First we talk about focus.
    Then we discuss energy.
    After that we cover rest.
    Finally we wrap up.
    """

    private func loaded() -> SpeechSyncService {
        let service = SpeechSyncService()
        service.loadScript(fixture, textSize: 18, prompterWidth: 420)
        return service
    }

    func testLoadScriptInitializesCleanState() {
        let service = loaded()
        XCTAssertEqual(service.phrases.count, 6)
        XCTAssertEqual(service.currentWordIndex, 0)
        XCTAssertEqual(service.readThroughPhraseIndex, -1)
        XCTAssertEqual(service.activePhraseIndex, 0)
        XCTAssertEqual(service.scrollCharacterIndex, 0)
    }

    func testApplyTranscriptAdvancesPublishedState() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        XCTAssertGreaterThan(service.currentWordIndex, 0)
        XCTAssertGreaterThanOrEqual(service.readThroughPhraseIndex, 0,
                                    "finished sentences should be marked read")
        XCTAssertGreaterThanOrEqual(service.activePhraseIndex, 1)
    }

    func testTargetScrollOffsetIncreasesAsReadingProgresses() {
        let service = loaded()
        service.applyTranscript("welcome to the show")
        let early = service.targetScrollOffset(maxOffset: 10_000)

        service.applyTranscript(
            "welcome to the show today we cover three ideas first we talk about focus "
            + "then we discuss energy after that we cover rest finally we wrap up"
        )
        let late = service.targetScrollOffset(maxOffset: 10_000)

        XCTAssertGreaterThan(late, early, "scroll target must advance as the speaker progresses")
    }

    func testTargetScrollOffsetClampedToMax() {
        let service = loaded()
        service.applyTranscript(
            "welcome to the show today we cover three ideas first we talk about focus "
            + "then we discuss energy after that we cover rest finally we wrap up"
        )
        let offset = service.targetScrollOffset(maxOffset: 8)
        XCTAssertLessThanOrEqual(offset, 8)
        XCTAssertGreaterThanOrEqual(offset, 0)
    }

    func testMeasuredPhraseOffsetWinsOverCharacterEstimate() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        let active = service.activePhraseIndex

        // Overlay reports a real measured Y for the active phrase that differs
        // from the character-count estimate; the measured value must drive the
        // target (minus a small context margin), not the estimate.
        let measuredY: CGFloat = 640
        let measured = service.targetScrollOffset(
            maxOffset: 10_000,
            measuredPhraseOffsets: [active: measuredY]
        )
        let estimate = service.targetScrollOffset(maxOffset: 10_000)

        XCTAssertNotEqual(measured, estimate,
                          "measured layout should override the coarse character estimate")
        XCTAssertLessThanOrEqual(measured, measuredY,
                                 "target keeps a little context above the active phrase")
        XCTAssertGreaterThan(measured, measuredY - 60,
                             "context margin should be small, not a full screen")
    }

    func testMeasuredOffsetFallsBackToEstimateWhenMissing() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        // No measurement for the active phrase -> fall back to character estimate.
        let withEmpty = service.targetScrollOffset(maxOffset: 10_000, measuredPhraseOffsets: [:])
        let estimate = service.targetScrollOffset(maxOffset: 10_000)
        XCTAssertEqual(withEmpty, estimate)
    }

    func testMeasuredOffsetClampedToMax() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        let active = service.activePhraseIndex
        let clamped = service.targetScrollOffset(
            maxOffset: 12,
            measuredPhraseOffsets: [active: 5_000]
        )
        XCTAssertLessThanOrEqual(clamped, 12)
        XCTAssertGreaterThanOrEqual(clamped, 0)
    }

    func testLoadScriptResetsProgress() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        XCTAssertGreaterThan(service.currentWordIndex, 0)

        service.loadScript(fixture, textSize: 18, prompterWidth: 420)
        XCTAssertEqual(service.currentWordIndex, 0)
        XCTAssertEqual(service.readThroughPhraseIndex, -1)
        XCTAssertEqual(service.transcript, "")
    }

    func testDebugSnapshotReportsTranscriptTailAndState() {
        let service = loaded()
        service.applyTranscript("welcome to the show today we cover three ideas")
        let snapshot = service.debugSnapshot(maxOffset: 10_000)

        XCTAssertFalse(snapshot.transcriptTail.isEmpty)
        XCTAssertEqual(snapshot.currentWordIndex, service.currentWordIndex)
        XCTAssertEqual(snapshot.readThroughPhraseIndex, service.readThroughPhraseIndex)
        XCTAssertEqual(snapshot.activePhraseIndex, service.activePhraseIndex)
        XCTAssertEqual(snapshot.phraseCount, service.phrases.count)
        XCTAssertEqual(snapshot.maxOffset, 10_000)
        XCTAssertEqual(snapshot.targetOffset, service.targetScrollOffset(maxOffset: 10_000))
    }

    func testAlignerDiagnosticsExposedThroughService() {
        let service = loaded()
        service.applyTranscript("welcome to the show today")
        let diag = service.alignerDiagnostics
        XCTAssertEqual(diag.phraseCount, 6)
        XCTAssertEqual(diag.currentWordIndex, service.currentWordIndex)
    }
}
