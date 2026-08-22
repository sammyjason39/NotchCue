import AppKit
import SwiftUI

/// Stable host so the prompter panel receives live updates without recreating the window.
private struct PrompterPanelHost: View {
    @ObservedObject var appState: AppState

    var body: some View {
        PrompterOverlayView(appState: appState)
    }
}

final class PrompterPanel: NSPanel {
    /// Forwards a vertical scroll delta (in points, positive = scroll the script
    /// forward) from trackpad/mouse-wheel gestures over the prompter.
    var onScroll: ((CGFloat) -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        sharingType = .none
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = true
        contentMinSize = NSSize(width: 220, height: 70)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// The SwiftUI prompter has no scrollable container, so wheel events reach
    /// the panel here. We translate them into a scroll nudge instead of letting
    /// them fall through. This only affects the prompter panel, never the main
    /// editor window, which is a separate window with its own responder chain.
    override func scrollWheel(with event: NSEvent) {
        let amount: CGFloat
        if event.hasPreciseScrollingDeltas {
            amount = event.scrollingDeltaY
        } else {
            // Legacy wheel: deltaY is in lines, scale to a comfortable step.
            amount = event.deltaY * 16
        }
        guard amount != 0, let onScroll else {
            super.scrollWheel(with: event)
            return
        }
        // Natural direction: swiping/scrolling up reveals earlier text (offset
        // down), scrolling down advances the script (offset up).
        onScroll(-amount)
    }
}

@MainActor
final class PrompterWindowManager: NSObject, ObservableObject, NSWindowDelegate {
    @Published private(set) var isVisible = false
    @Published private(set) var isPrivacyTestVisible = false

    private var panel: PrompterPanel?
    private var hostingView: NSHostingView<PrompterPanelHost>?
    private weak var boundAppState: AppState?
    private var privacyTestPanel: NSPanel?

    /// True only while we are programmatically resizing/moving the panel, so the
    /// delegate callbacks don't write the computed frame back over the user's
    /// saved floating placement (and don't feedback-loop with Settings sliders).
    private var isApplyingFrame = false

    /// Show the prompter. When `screen` is nil the configured display (see
    /// `AppSettings.selectedDisplayNumber`) is resolved, falling back to the
    /// main display when that display is automatic or no longer connected.
    func show(appState: AppState, screen: NSScreen? = nil) {
        let target = screen ?? DisplaySelection.screen(
            for: appState.settings.selectedDisplayNumber,
            in: NSScreen.screens
        )
        guard let screen = target else { return }

        boundAppState = appState
        let frame = frameForMode(settings: appState.settings, screen: screen)

        if panel == nil {
            let panel = PrompterPanel(contentRect: frame)
            panel.delegate = self
            panel.onScroll = { [weak appState] amount in
                appState?.scrollEngine.nudge(by: amount)
            }
            let host = PrompterPanelHost(appState: appState)
            let hosting = NSHostingView(rootView: host)
            hosting.frame = NSRect(origin: .zero, size: frame.size)
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
            self.panel = panel
            self.hostingView = hosting
        } else {
            applyFrame(frame)
            if let hostingView {
                hostingView.rootView = PrompterPanelHost(appState: appState)
                hostingView.frame = panel?.contentView?.bounds ?? .zero
            }
        }

        panel?.orderFrontRegardless()
        isVisible = true
    }

    func hide() {
        panel?.orderOut(nil)
        isVisible = false
    }

    func close() {
        panel?.delegate = nil
        panel?.onScroll = nil
        panel?.close()
        panel = nil
        hostingView = nil
        boundAppState = nil
        isVisible = false
    }

    func updateFrame(settings: AppSettings, screen: NSScreen? = nil) {
        let target = screen ?? DisplaySelection.screen(
            for: settings.selectedDisplayNumber,
            in: NSScreen.screens
        )
        guard panel != nil, let target else { return }
        applyFrame(frameForMode(settings: settings, screen: target))
    }

    private func applyFrame(_ frame: NSRect) {
        guard let panel else { return }
        isApplyingFrame = true
        panel.setFrame(frame, display: true)
        isApplyingFrame = false
    }

    // MARK: - NSWindowDelegate

    func windowDidMove(_ notification: Notification) {
        persistFloatingFrameIfNeeded()
    }

    func windowDidResize(_ notification: Notification) {
        persistFloatingFrameIfNeeded()
    }

    /// Persist the panel's live frame back to settings, but only in floating
    /// mode (notch placement is computed, not user-positioned) and only when the
    /// move/resize came from the user rather than our own `applyFrame`.
    private func persistFloatingFrameIfNeeded() {
        guard !isApplyingFrame,
              let panel,
              let settings = boundAppState?.settings,
              settings.displayMode == .floating else { return }

        let frame = panel.frame
        settings.floatingOriginX = Double(frame.origin.x)
        settings.floatingOriginY = Double(frame.origin.y)
        settings.prompterWidth = Double(frame.size.width)
        settings.prompterHeight = Double(frame.size.height)
    }

    private func frameForMode(settings: AppSettings, screen: NSScreen) -> NSRect {
        let screenFrame = screen.frame
        let width = settings.prompterWidth
        let height = settings.prompterHeight

        switch settings.displayMode {
        case .notch:
            let topInset = screen.safeAreaInsets.top
            let menuBarHeight = screenFrame.height - screen.visibleFrame.maxY
            let y = screenFrame.maxY - menuBarHeight - topInset - height - 4
            let x = screenFrame.midX - width / 2
            return NSRect(x: x, y: y, width: width, height: height)
        case .floating:
            return NSRect(
                x: settings.floatingOriginX,
                y: settings.floatingOriginY,
                width: width,
                height: height
            )
        }
    }

    // MARK: - Screen-share privacy self-test

    /// Show a bright, unmistakable banner on a dedicated panel that uses the
    /// SAME privacy-critical configuration as the prompter (`sharingType =
    /// .none`). The user shares their screen and confirms the banner is absent
    /// from the share — proving the prompter would be hidden too.
    func showPrivacyTest(screen: NSScreen? = NSScreen.main) {
        let target = screen ?? NSScreen.main
        guard let target else { return }

        if privacyTestPanel == nil {
            let size = NSSize(width: 560, height: 220)
            let origin = NSPoint(
                x: target.frame.midX - size.width / 2,
                y: target.frame.midY - size.height / 2
            )
            let panel = NSPanel(
                contentRect: NSRect(origin: origin, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            // The whole point of the test: this must be invisible to shares.
            panel.sharingType = .none
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false

            let hosting = NSHostingView(rootView: PrivacyTestBannerView())
            hosting.frame = NSRect(origin: .zero, size: size)
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
            privacyTestPanel = panel
        }

        privacyTestPanel?.orderFrontRegardless()
        isPrivacyTestVisible = true
    }

    func hidePrivacyTest() {
        privacyTestPanel?.orderOut(nil)
        privacyTestPanel?.close()
        privacyTestPanel = nil
        isPrivacyTestVisible = false
    }
}
