import Foundation

@MainActor
final class ScrollEngine: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var targetOffset: CGFloat = 0
    @Published var isPaused = false
    @Published var isRunning = false

    private var lastTick = Date()
    private let manualBasePixelsPerSecond = 40.0

    func reset() {
        offset = 0
        targetOffset = 0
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

    func setPaused(_ paused: Bool) {
        isPaused = paused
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

        if snap || abs(diff) < 2 {
            offset = clampedTarget
            return
        }

        let delta = tickDelta()
        let catchUpRate = 120.0 * speed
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
