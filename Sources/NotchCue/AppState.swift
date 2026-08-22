import AppKit
import Combine
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    @Published var settings = AppSettings.shared
    @Published var scripts: [ScriptDocument] = []
    @Published var selectedScript: ScriptDocument?
    @Published private(set) var sessionState: PrompterSessionState = .idle
    @Published var countdownValue = 0
    @Published var showOnboarding = false
    @Published var contentHeight: CGFloat = 0
    @Published var statusMessage = "Ready"

    var isPrompterActive: Bool { sessionState.isRunning }
    var isCountingDown: Bool {
        if case .countingDown = sessionState { return true }
        return false
    }
    var isLaunching: Bool { sessionState.isBusy }
    var canStartPrompter: Bool { sessionState.canStart }

    let voiceMonitor = VoiceMonitor()
    let speechSync = SpeechSyncService()
    let scrollEngine = ScrollEngine()
    let windowManager = PrompterWindowManager()

    private var scrollTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var lastReadPhraseIndex = -1
    /// Set for the current session when the user chose Speech Sync but the
    /// recognizer could not start (denied, or no on-device model and cloud not
    /// opted in). The prompter then falls back to manual continuous scroll so
    /// it stays usable instead of silently never advancing.
    private var voiceSyncUnavailable = false

    /// The main editor window, captured by `MainWindowAccessor`. Held weakly so
    /// it can be hidden/restored for presentation mode without retaining it.
    private weak var editorWindow: NSWindow?

    /// Measured top-edge Y of each phrase, reported by the prompter overlay.
    /// Empty until the first layout pass; the scroll target falls back to the
    /// character estimate until it fills in.
    private var phraseOffsets: [Int: CGFloat] = [:]
    private var progressGate = ProgressGate()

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
        guard sessionState.canStart else { return }
        guard let script = selectedScript, !script.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            statusMessage = "Add script text first"
            return
        }

        sessionState = .requestingPermissions
        statusMessage = "Starting prompter…"

        Task {
            defer {
                if case .requestingPermissions = sessionState {
                    sessionState = .idle
                }
            }

            // Permission is only a prerequisite for Speech Sync, and even then
            // it is not a hard gate: a denied mic/speech recognizer degrades to
            // manual scrolling in `launchPrompter` instead of blocking the
            // prompter. Manual mode requires nothing and launches immediately.
            if PrompterStartPlan.requiresVoiceCapture(scrollMode: settings.scrollMode) {
                await prepareVoiceCapture()
            } else if voiceMonitor.permissionGranted, !voiceMonitor.isRunning {
                // Manual mode never prompts for the mic, but if it was already
                // authorized we keep the voice meter alive — without blocking.
                voiceMonitor.startMonitoring()
            }

            if settings.countdownSeconds > 0 {
                beginCountdown(with: script.body)
            } else {
                launchPrompter(with: script.body)
            }
        }
    }

    /// Acquire microphone and speech permission for Speech Sync and start the
    /// voice meter when the mic is granted. This never blocks the prompter: a
    /// denied permission simply leaves the meter/recognizer unstarted, and
    /// `launchPrompter` falls back to manual scrolling for the session.
    private func prepareVoiceCapture() async {
        let mic = await voiceMonitor.requestPermission()
        if mic, !voiceMonitor.isRunning {
            voiceMonitor.startMonitoring()
        }
        _ = await speechSync.requestSpeechPermission()
    }

    private func beginCountdown(with scriptBody: String) {
        sessionState = .countingDown
        countdownValue = settings.countdownSeconds
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if self.countdownValue <= 1 {
                    timer.invalidate()
                    self.launchPrompter(with: scriptBody)
                } else {
                    self.countdownValue -= 1
                }
            }
        }
    }

    func updatePhraseOffsets(_ offsets: [Int: CGFloat]) {
        guard !offsets.isEmpty else { return }
        phraseOffsets = offsets
    }

    private func launchPrompter(with scriptBody: String) {
        lastReadPhraseIndex = -1
        phraseOffsets = [:]
        voiceSyncUnavailable = false
        progressGate.reset()
        scrollEngine.reset()
        scrollEngine.start()

        speechSync.loadScript(
            scriptBody,
            textSize: settings.textSize,
            prompterWidth: settings.prompterWidth
        )

        if settings.scrollMode == .voice {
            // Speech Sync only drives the prompter when the microphone is
            // actually capturing audio AND recognition starts. If the mic was
            // denied (no audio to recognize) or recognition couldn't start
            // (denied / no on-device model and cloud off), fall back to manual
            // scroll for this session so the prompter still advances.
            let microphoneCapturing = voiceMonitor.isRunning
            let speechStarted = microphoneCapturing ? speechSync.start() : false
            voiceSyncUnavailable = PrompterStartPlan.voiceSyncUnavailable(
                scrollMode: .voice,
                microphoneCapturing: microphoneCapturing,
                speechRecognitionStarted: speechStarted
            )
        }

        windowManager.show(appState: self)
        sessionState = .running
        // Presentation mode: hide the editor so only the prompter is on screen.
        // Menu commands (Stop ⌘., speed ⌘↑/↓) and the prompter key monitor keep
        // working because they are app-level, not tied to the editor window.
        if settings.presentationMode {
            editorWindow?.orderOut(nil)
        }
        statusMessage = PrompterStartPlan.statusMessage(
            scrollMode: settings.scrollMode,
            voiceSyncUnavailable: voiceSyncUnavailable,
            speechErrorMessage: speechSync.errorMessage,
            microphoneErrorMessage: voiceMonitor.errorMessage
        )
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
        sessionState = .idle
        voiceSyncUnavailable = false
        scrollTimer?.invalidate()
        scrollTimer = nil
        removePrompterKeyMonitor()
        // Always restore the editor — even if presentation mode was off — so the
        // user can never be stranded with a hidden window.
        editorWindow?.makeKeyAndOrderFront(nil)
        statusMessage = "Prompter stopped"
    }

    /// Capture the main editor window for presentation mode. The prompter and
    /// privacy-test panels are NSPanel subclasses we never want to register here.
    func registerEditorWindow(_ window: NSWindow) {
        guard !(window is PrompterPanel) else { return }
        editorWindow = window
    }

    // MARK: - Script import / export

    func importScript(from url: URL) async {
        let contents: String
        do {
            contents = try readText(from: url)
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
            return
        }

        let document = ScriptIO.importDocument(fileName: url.lastPathComponent, contents: contents)
        do {
            let saved = try await ScriptStore.shared.save(document)
            if let index = scripts.firstIndex(where: { $0.id == saved.id }) {
                scripts[index] = saved
            } else {
                scripts.append(saved)
            }
            selectScript(saved)
            statusMessage = "Imported “\(saved.title)”"
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    func exportScript(_ script: ScriptDocument, to url: URL) async {
        let format = ScriptTextFormat.from(fileExtension: url.pathExtension)
        let text = ScriptIO.exportText(for: script, format: format)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            statusMessage = "Exported to \(url.lastPathComponent)"
        } catch {
            statusMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    /// Read text trying UTF-8 first, then falling back to the platform's
    /// auto-detected encoding so imports don't fail on a non-UTF-8 file.
    private func readText(from url: URL) throws -> String {
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            return try String(contentsOf: url)
        }
    }

    func presentImportPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = Self.scriptContentTypes
        panel.prompt = "Import"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await importScript(from: url) }
    }

    func presentExportPanel() {
        guard let script = selectedScript else {
            statusMessage = "Select a script to export"
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = Self.scriptContentTypes
        panel.nameFieldStringValue = "\(Self.sanitizedFileName(script.title)).txt"
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { await exportScript(script, to: url) }
    }

    /// Plain-text and Markdown content types for the import/export panels.
    private static let scriptContentTypes: [UTType] = {
        var types: [UTType] = [.plainText, .text]
        for ext in ["md", "markdown"] {
            if let type = UTType(filenameExtension: ext) {
                types.append(type)
            }
        }
        return types
    }()

    /// Strip path separators from a title so it is safe as a default filename.
    private static func sanitizedFileName(_ title: String) -> String {
        let cleaned = title
            .components(separatedBy: CharacterSet(charactersIn: "/:\\"))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Script" : cleaned
    }

    // MARK: - Screen-share privacy self-test

    func startPrivacyTest() {
        windowManager.showPrivacyTest()
    }

    func stopPrivacyTest() {
        windowManager.hidePrivacyTest()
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

        // When Speech Sync was requested but couldn't start, drive the session
        // as manual so the prompter still advances instead of stalling.
        let mode: ScrollMode = (settings.scrollMode == .voice && voiceSyncUnavailable) ? .manual : settings.scrollMode

        switch mode {
        case .voice:
            scrollEngine.targetOffset = speechSync.targetScrollOffset(
                maxOffset: maxOff,
                measuredPhraseOffsets: phraseOffsets
            )
            let phraseDone = speechSync.readThroughPhraseIndex > lastReadPhraseIndex
            if phraseDone {
                lastReadPhraseIndex = speechSync.readThroughPhraseIndex
            }
            // Line-by-line: smooth scroll while you read the current line; snap
            // forward only when a full line is recognized as finished.
            let transcriptFresh = Date().timeIntervalSince(speechSync.lastTranscriptAt) < 0.4
            let voiceActive = voiceMonitor.isSpeaking || transcriptFresh
            let lineProgress = progressGate.shouldAdvance(
                wordIndex: speechSync.currentWordIndex
            )
            if phraseDone {
                scrollEngine.followTarget(
                    speed: settings.scrollSpeed,
                    maxOffset: maxOff,
                    snap: true
                )
            } else if voiceActive || lineProgress {
                scrollEngine.followTarget(
                    speed: settings.scrollSpeed,
                    maxOffset: maxOff,
                    snap: false
                )
            }
        case .manual:
            scrollEngine.advanceManual(speed: settings.scrollSpeed, maxOffset: maxOff)
        }

        NotchCueDebug.log(
            "mode=\(mode.rawValue) offset=\(scrollEngine.offset) "
            + "target=\(scrollEngine.targetOffset) maxScrollOffset=\(maxOff) contentHeight=\(contentHeight)"
        )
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
