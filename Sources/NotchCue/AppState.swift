import AppKit
import Combine
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var settings = AppSettings.shared
    @Published var scripts: [ScriptDocument] = []
    @Published var selectedScript: ScriptDocument?
    @Published var isPrompterActive = false
    @Published var isCountingDown = false
    @Published var countdownValue = 0
    @Published var showOnboarding = false
    @Published var contentHeight: CGFloat = 0
    @Published var statusMessage = "Ready"
    @Published private(set) var isLaunching = false

    let voiceMonitor = VoiceMonitor()
    let speechSync = SpeechSyncService()
    let scrollEngine = ScrollEngine()
    let windowManager = PrompterWindowManager()

    private var scrollTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var lastReadPhraseIndex = -1

    init() {
        scrollEngine.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        voiceMonitor.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        speechSync.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        voiceMonitor.onAudioBuffer = { [weak self] buffer in
            Task { @MainActor in
                self?.speechSync.appendAudioBuffer(buffer)
            }
        }

        Task { await bootstrap() }
    }

    func bootstrap() async {
        do {
            scripts = try await ScriptStore.shared.loadScripts()
            if let id = settings.selectedScriptID,
               let match = scripts.first(where: { $0.id == id }) {
                selectedScript = match
            } else {
                selectedScript = scripts.first
                settings.selectedScriptID = selectedScript?.id
            }
        } catch {
            statusMessage = "Failed to load scripts: \(error.localizedDescription)"
            scripts = [ScriptDocument.welcome]
            selectedScript = scripts.first
        }

        _ = await speechSync.requestSpeechPermission()
        await ensureVoiceListening()
    }

    func ensureVoiceListening() async {
        let mic = await voiceMonitor.requestPermission()
        guard mic else {
            statusMessage = voiceMonitor.errorMessage ?? "Microphone permission needed"
            return
        }
        if !voiceMonitor.isRunning {
            voiceMonitor.startMonitoring()
        }
    }

    func selectScript(_ script: ScriptDocument) {
        selectedScript = script
        settings.selectedScriptID = script.id
    }

    func saveCurrentScript() async {
        guard var script = selectedScript else { return }
        do {
            script = try await ScriptStore.shared.save(script)
            if let index = scripts.firstIndex(where: { $0.id == script.id }) {
                scripts[index] = script
            }
            selectedScript = script
            statusMessage = "Saved"
        } catch {
            statusMessage = "Save failed: \(error.localizedDescription)"
        }
    }

    func createScript() async {
        do {
            let script = try await ScriptStore.shared.createNew()
            scripts.append(script)
            selectScript(script)
        } catch {
            statusMessage = "Could not create script"
        }
    }

    func deleteScript(_ script: ScriptDocument) async {
        do {
            try await ScriptStore.shared.delete(script)
            scripts.removeAll { $0.id == script.id }
            scripts = try await ScriptStore.shared.loadScripts()
            selectedScript = scripts.first
            settings.selectedScriptID = selectedScript?.id
        } catch {
            statusMessage = "Delete failed"
        }
    }

    func startPrompter() {
        guard !isPrompterActive, !isLaunching, !isCountingDown else { return }
        guard let script = selectedScript, !script.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            statusMessage = "Add script text first"
            return
        }

        isLaunching = true
        statusMessage = "Starting prompter…"

        Task {
            defer { isLaunching = false }

            let mic = await voiceMonitor.requestPermission()
            guard mic else {
                statusMessage = voiceMonitor.errorMessage ?? "Microphone required"
                return
            }

            if settings.scrollMode == .voice {
                let speech = await speechSync.requestSpeechPermission()
                guard speech else {
                    statusMessage = speechSync.errorMessage ?? "Speech recognition required"
                    return
                }
            }

            if !voiceMonitor.isRunning {
                voiceMonitor.startMonitoring()
            }

            if settings.countdownSeconds > 0 {
                beginCountdown(with: script.body)
            } else {
                launchPrompter(with: script.body)
            }
        }
    }

    private func beginCountdown(with scriptBody: String) {
        isCountingDown = true
        countdownValue = settings.countdownSeconds
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if self.countdownValue <= 1 {
                    timer.invalidate()
                    self.isCountingDown = false
                    self.launchPrompter(with: scriptBody)
                } else {
                    self.countdownValue -= 1
                }
            }
        }
    }

    private func launchPrompter(with scriptBody: String) {
        lastReadPhraseIndex = -1
        scrollEngine.reset()
        scrollEngine.start()

        speechSync.loadScript(
            scriptBody,
            textSize: settings.textSize,
            prompterWidth: settings.prompterWidth
        )

        if settings.scrollMode == .voice {
            speechSync.start()
        }

        windowManager.show(appState: self)
        isPrompterActive = true
        statusMessage = settings.scrollMode == .voice
            ? "Read aloud — finished sentences turn grey and scroll forward"
            : "Prompter running"
        startScrollLoop()
    }

    func startScrollLoop() {
        scrollTimer?.invalidate()
        scrollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateScroll()
            }
        }
        if let scrollTimer {
            RunLoop.main.add(scrollTimer, forMode: .common)
        }
        installPrompterKeyMonitor()
    }

    func stopPrompter() {
        scrollEngine.stop()
        speechSync.stop()
        windowManager.hide()
        isPrompterActive = false
        isLaunching = false
        scrollTimer?.invalidate()
        scrollTimer = nil
        removePrompterKeyMonitor()
        statusMessage = "Prompter stopped"
    }

    private var keyMonitor: Any?

    private func installPrompterKeyMonitor() {
        removePrompterKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isPrompterActive else { return event }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            switch event.keyCode {
            case 126:
                if flags.contains(.command) { self.adjustSpeed(by: 0.1); return nil }
                if flags.contains(.shift) { self.nudgeScroll(by: -40); return nil }
            case 125:
                if flags.contains(.command) { self.adjustSpeed(by: -0.1); return nil }
                if flags.contains(.shift) { self.nudgeScroll(by: 40); return nil }
            default: break
            }
            return event
        }
    }

    private func removePrompterKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    func adjustSpeed(by delta: Double) {
        settings.scrollSpeed = min(3, max(0.2, settings.scrollSpeed + delta))
    }

    func nudgeScroll(by amount: CGFloat) {
        scrollEngine.nudge(by: amount)
    }

    private func updateScroll() {
        guard isPrompterActive else { return }

        speechSync.updateLayout(textSize: settings.textSize, prompterWidth: settings.prompterWidth)
        let maxOff = maxScrollOffset

        switch settings.scrollMode {
        case .voice:
            scrollEngine.targetOffset = speechSync.targetScrollOffset(maxOffset: maxOff)
            let phraseDone = speechSync.readThroughPhraseIndex > lastReadPhraseIndex
            if phraseDone {
                lastReadPhraseIndex = speechSync.readThroughPhraseIndex
            }
            scrollEngine.followTarget(
                speed: settings.scrollSpeed,
                maxOffset: maxOff,
                snap: phraseDone
            )
        case .manual:
            scrollEngine.advanceManual(speed: settings.scrollSpeed, maxOffset: maxOff)
        }
    }

    private var maxScrollOffset: CGFloat {
        let visible = CGFloat(settings.prompterHeight) - 28
        if contentHeight > visible {
            return contentHeight - visible
        }
        let phraseEstimate = CGFloat(speechSync.phrases.count) * CGFloat(settings.textSize * 2.4)
        return max(0, phraseEstimate - visible)
    }
}
