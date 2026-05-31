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
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PrompterWindowManager: ObservableObject {
    @Published private(set) var isVisible = false

    private var panel: PrompterPanel?
    private var hostingView: NSHostingView<PrompterPanelHost>?
    private weak var boundAppState: AppState?

    func show(appState: AppState, screen: NSScreen? = NSScreen.main) {
        guard let screen else { return }

        boundAppState = appState
        let frame = frameForMode(settings: appState.settings, screen: screen)

        if panel == nil {
            let panel = PrompterPanel(contentRect: frame)
            let host = PrompterPanelHost(appState: appState)
            let hosting = NSHostingView(rootView: host)
            hosting.frame = NSRect(origin: .zero, size: frame.size)
            hosting.autoresizingMask = [.width, .height]
            panel.contentView = hosting
            self.panel = panel
            self.hostingView = hosting
        } else {
            panel?.setFrame(frame, display: true)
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
        panel?.close()
        panel = nil
        hostingView = nil
        boundAppState = nil
        isVisible = false
    }

    func updateFrame(settings: AppSettings, screen: NSScreen? = NSScreen.main) {
        guard let panel, let screen else { return }
        let frame = frameForMode(settings: settings, screen: screen)
        panel.setFrame(frame, display: true)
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
}
