import Foundation

/// Decides whether voice-driven catch-up scrolling should advance, based on how
/// recently the speaker made progress. This implements the "silence pause":
/// after a natural pause (no new aligned words for `staleAfter` seconds) the
/// page holds instead of drifting forward on stale targets. It is deliberately
/// distinct from a manual click-pause — it resumes automatically the moment
/// alignment advances again.
struct ProgressGate {
    var staleAfter: TimeInterval

    private(set) var lastAdvance: Date
    private var lastWordIndex: Int

    init(staleAfter: TimeInterval = 0.75, now: Date = Date()) {
        self.staleAfter = staleAfter
        self.lastAdvance = now
        self.lastWordIndex = 0
    }

    /// Record the latest alignment position and return whether scrolling should
    /// advance right now. Returns `true` while the speaker is making progress
    /// (or within the stale window), `false` once progress has gone stale.
    mutating func shouldAdvance(wordIndex: Int, now: Date = Date()) -> Bool {
        if wordIndex > lastWordIndex {
            lastWordIndex = wordIndex
            lastAdvance = now
        }
        return now.timeIntervalSince(lastAdvance) <= staleAfter
    }

    mutating func reset(now: Date = Date()) {
        lastAdvance = now
        lastWordIndex = 0
    }
}

@MainActor
final class ScrollEngine: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var targetOffset: CGFloat = 0
    /// Effective pause state — the engine holds while EITHER the user clicked
    /// pause OR is hovering the prompter. Read-only so the two sources can't be
    /// clobbered by a single setter.
    @Published private(set) var isPaused = false
    @Published var isRunning = false

    /// A deliberate, sticky pause toggled by the pause button. Survives the
    /// pointer leaving the prompter — only another click clears it.
    private var clickPaused = false
    /// A transient pause that lasts only while the pointer is over the prompter
    /// body, so a reader can hover to hold position and resume on mouse-out.
    private var hoverPaused = false

    private var lastTick = Date()
    private let manualBasePixelsPerSecond = 40.0

    func reset() {
        offset = 0
        targetOffset = 0
        clickPaused = false
        hoverPaused = false
        isPaused = false
        lastTick = Date()
    }

    func start() {
        isRunning = true
        lastTick = Date()
    }

    func stop() {
        isRunning = false
    }

    /// Sets the sticky click-pause. Kept as the canonical manual-pause entry
    /// point; it does not touch the hover source.
    func setPaused(_ paused: Bool) {
        setClickPaused(paused)
    }

    /// Sticky pause from the pause button — independent of hover.
    func setClickPaused(_ paused: Bool) {
        clickPaused = paused
        recomputePaused()
    }

    /// Transient pause while the pointer is over the prompter body. Releasing
    /// hover must not resume a deliberate click-pause, so the effective state is
    /// the OR of both sources.
    func setHoverPaused(_ paused: Bool) {
        hoverPaused = paused
        recomputePaused()
    }

    private func recomputePaused() {
        isPaused = clickPaused || hoverPaused
    }

    func nudge(by amount: CGFloat) {
        offset = max(0, offset + amount)
        targetOffset = offset
    }

    /// Speech sync — snap quickly when phrase changes, smooth otherwise.
    func followTarget(speed: Double, maxOffset: CGFloat, snap: Bool = false) {
        guard isRunning, !isPaused, maxOffset >= 0 else { return }

        let clampedTarget = min(max(0, targetOffset), max(0, maxOffset))
        let diff = clampedTarget - offset

        if snap || abs(diff) < 4 {
            offset = clampedTarget
            return
        }

        let delta = tickDelta()
        let catchUpRate = 90.0 * speed
        let step = CGFloat(delta * catchUpRate)
        offset += diff > 0 ? min(step, diff) : max(-step, diff)
    }

    func advanceManual(speed: Double, maxOffset: CGFloat) {
        guard isRunning, !isPaused, maxOffset > 0 else { return }

        let delta = tickDelta()
        let pixelsPerSecond = manualBasePixelsPerSecond * speed
        offset = min(offset + CGFloat(delta * pixelsPerSecond), maxOffset)
        targetOffset = offset
    }

    private func tickDelta() -> TimeInterval {
        let now = Date()
        let delta = now.timeIntervalSince(lastTick)
        lastTick = now
        return delta
    }
}
