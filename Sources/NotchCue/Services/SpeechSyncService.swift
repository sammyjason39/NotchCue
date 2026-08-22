import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechSyncService: ObservableObject {
    /// Observable lifecycle of the speech recognizer, so the UI can show why
    /// Speech Sync is or is not advancing instead of failing silently.
    enum RecognitionState: Equatable {
        case idle
        case listening
        case restarting
        case unavailable
        case denied
    }

    @Published private(set) var transcript = ""
    @Published private(set) var phrases: [ScriptAligner.Phrase] = []
    @Published private(set) var readThroughPhraseIndex = -1
    @Published private(set) var activePhraseIndex = 0
    @Published private(set) var scrollCharacterIndex = 0
    @Published private(set) var currentWordIndex = 0
    @Published private(set) var isActive = false
    @Published private(set) var speechAuthorized = false
    @Published private(set) var recognitionState: RecognitionState = .idle
    @Published private(set) var errorMessage: String?

    /// True once at least one script word has been matched — not merely when
    /// the mic is active or a transcript string exists.
    var hasMatchedScript: Bool { currentWordIndex > 0 }

    /// Non-empty cumulative transcript from the recognizer.
    var hasTranscript: Bool { !transcript.isEmpty }

    private var aligner = ScriptAligner()
    private var layoutMap = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
    private var scriptText = ""
    private var recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var lastCompletedPhrase = -1
    private var locale: Locale = .current

    // Small rolling audio buffer so a recognizer restart can be primed with the
    // last fraction of a second of speech instead of dropping mid-word audio.
    private var recentBuffers: [AVAudioPCMBuffer] = []
    private var retainedFrames: AVAudioFramePosition = 0
    private var replayBufferOnNextStart = false
    private let maxRetainedSeconds = 0.8

    /// Updated on every partial transcript — used to avoid treating slow
    /// alignment as "silence" while the recognizer is still streaming text.
    private(set) var lastTranscriptAt = Date.distantPast


    func requestSpeechPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                Task { @MainActor in
                    self.speechAuthorized = status == .authorized
                    if !self.speechAuthorized {
                        self.errorMessage = "Speech recognition denied. Enable in System Settings → Privacy → Speech Recognition."
                    }
                    continuation.resume(returning: self.speechAuthorized)
                }
            }
        }
    }

    func loadScript(_ text: String, textSize: Double, prompterWidth: Double) {
        scriptText = text
        layoutMap = ScriptLayoutMap(textSize: textSize, prompterWidth: prompterWidth)
        aligner.build(from: text)
        phrases = aligner.phrases
        transcript = ""
        readThroughPhraseIndex = -1
        activePhraseIndex = 0
        scrollCharacterIndex = 0
        currentWordIndex = 0
        lastCompletedPhrase = -1
    }

    func updateLayout(textSize: Double, prompterWidth: Double) {
        layoutMap = ScriptLayoutMap(textSize: textSize, prompterWidth: prompterWidth)
    }

    func spokenWordCount(in phraseIndex: Int) -> Int {
        aligner.spokenWordCount(in: phraseIndex)
    }

    /// Begin Speech Sync. Returns `true` only when a recognition task actually
    /// started; `false` (with `errorMessage`/`recognitionState` set and
    /// `isActive` left `false`) when recognition is denied or unavailable, so
    /// callers never assume Speech Sync is driving the prompter when it isn't.
    @discardableResult
    func start(locale: Locale = .current) -> Bool {
        stop()
        self.locale = locale
        replayBufferOnNextStart = false
        return beginRecognition()
    }

    func appendAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        recognitionRequest?.append(buffer)
        retainRecentBuffer(buffer)
    }

    func stop() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        recentBuffers.removeAll()
        retainedFrames = 0
        replayBufferOnNextStart = false
        isActive = false
        recognitionState = .idle
    }

    private func retainRecentBuffer(_ buffer: AVAudioPCMBuffer) {
        guard buffer.frameLength > 0, buffer.format.sampleRate > 0 else { return }
        recentBuffers.append(buffer)
        retainedFrames += AVAudioFramePosition(buffer.frameLength)
        let maxFrames = AVAudioFramePosition(buffer.format.sampleRate * maxRetainedSeconds)
        while retainedFrames > maxFrames, recentBuffers.count > 1 {
            let dropped = recentBuffers.removeFirst()
            retainedFrames -= AVAudioFramePosition(dropped.frameLength)
        }
    }

    /// Character-estimate scroll target. Used as the fallback before the
    /// overlay has measured real phrase positions, and by logic-only tests.
    func targetScrollOffset(maxOffset: CGFloat) -> CGFloat {
        targetScrollOffset(maxOffset: maxOffset, measuredPhraseOffsets: [:])
    }

    /// Preferred scroll target. When the overlay has measured the active
    /// phrase's real Y position it wins over the character estimate, which is
    /// only a coarse approximation of where wrapped text actually sits.
    func targetScrollOffset(maxOffset: CGFloat, measuredPhraseOffsets: [Int: CGFloat]) -> CGFloat {
        let raw: CGFloat
        if let measured = measuredPhraseOffsets[activePhraseIndex] {
            // Keep a little context line above the active sentence.
            raw = measured - layoutMap.lineHeight * 0.5
        } else {
            raw = layoutMap.scrollOffset(forPhraseStartCharacter: scrollCharacterIndex, in: scriptText)
        }
        return min(max(0, raw), max(0, maxOffset))
    }

    // MARK: - Diagnostics

    /// Core alignment state, for tests and `NOTCHCUE_DEBUG` logging.
    var alignerDiagnostics: ScriptAligner.Diagnostics { aligner.diagnostics }

    struct SyncDebugSnapshot: Equatable {
        let transcriptTail: String
        let currentWordIndex: Int
        let readThroughPhraseIndex: Int
        let activePhraseIndex: Int
        let scrollCharacterIndex: Int
        let phraseCount: Int
        let targetOffset: CGFloat
        let maxOffset: CGFloat
    }

    func debugSnapshot(maxOffset: CGFloat) -> SyncDebugSnapshot {
        let tail = transcript.split(separator: " ").suffix(8).joined(separator: " ")
        return SyncDebugSnapshot(
            transcriptTail: tail,
            currentWordIndex: currentWordIndex,
            readThroughPhraseIndex: readThroughPhraseIndex,
            activePhraseIndex: activePhraseIndex,
            scrollCharacterIndex: scrollCharacterIndex,
            phraseCount: phrases.count,
            targetOffset: targetScrollOffset(maxOffset: maxOffset),
            maxOffset: maxOffset
        )
    }

    /// Test/diagnostics seam: drive the published sync state from a transcript
    /// through the exact same path the live recognizer uses.
    func applyTranscript(_ text: String) {
        if text != transcript {
            lastTranscriptAt = Date()
        }
        transcript = text
        aligner.align(transcript: text)
        syncPublishedAlignment()

        NotchCueDebug.log(
            "transcript=\"\(text.suffix(48))\" cwi=\(currentWordIndex) "
            + "read=\(readThroughPhraseIndex) active=\(activePhraseIndex) scrollChar=\(scrollCharacterIndex)"
        )
    }

    /// Returns `true` if a recognition task was created. On every early-return
    /// failure it resets `isActive` so neither this service nor `AppState`
    /// reports Speech Sync as running when it is not.
    @discardableResult
    private func beginRecognition() -> Bool {
        guard speechAuthorized else {
            errorMessage = "Speech recognition not authorized."
            recognitionState = .denied
            isActive = false
            return false
        }

        recognizer = SFSpeechRecognizer(locale: locale)
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognizer unavailable for this language."
            recognitionState = .unavailable
            isActive = false
            return false
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = false
        request.taskHint = .dictation

        let hints = contextualStringsFromScript()
        if !hints.isEmpty {
            request.contextualStrings = hints
        }

        // On-device first: it is private (no audio leaves the machine) and matches
        // NotchCue's local-only promise. Only fall back to Apple's server
        // recognition when the user has explicitly opted in.
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        } else if !AppSettings.shared.allowServerSpeechRecognition {
            errorMessage = "On-device speech recognition isn’t available for this language. "
                + "Enable cloud recognition in Settings to use Speech Sync, or switch to Manual scrolling."
            recognitionState = .unavailable
            isActive = false
            return false
        }

        // Re-prime a restarted recognizer with the most recent audio so words
        // spoken across the restart boundary are not lost.
        if replayBufferOnNextStart {
            for buffer in recentBuffers {
                request.append(buffer)
            }
            replayBufferOnNextStart = false
        }

        recognitionRequest = request
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.handleRecognitionResult(result)
                }
                if let error {
                    let ns = error as NSError
                    if ns.code != 301, ns.code != 216 {
                        self.errorMessage = error.localizedDescription
                    }
                    if self.isActive {
                        self.scheduleRecognitionRestart()
                    }
                } else if result?.isFinal == true, self.isActive {
                    self.scheduleRecognitionRestart()
                }
            }
        }

        isActive = true
        recognitionState = .listening
        errorMessage = nil
        return true
    }

    private func scheduleRecognitionRestart() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        if isActive { recognitionState = .restarting }
        replayBufferOnNextStart = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, self.isActive else { return }
            self.beginRecognition()
        }
    }

    private func handleRecognitionResult(_ result: SFSpeechRecognitionResult) {
        let text = result.bestTranscription.formattedString
        if text != transcript {
            lastTranscriptAt = Date()
        }
        transcript = text

        // Low-latency word advance from fresh segments before full-string align.
        let newSegments = result.bestTranscription.segments
        if !newSegments.isEmpty {
            let newWords = newSegments.map { ScriptAligner.normalize($0.substring) }.flatMap { $0 }
            aligner.advanceThroughRecognizedWords(newWords)
        }

        aligner.align(transcript: text)
        syncPublishedAlignment()

        NotchCueDebug.log(
            "transcript=\"\(text.suffix(48))\" cwi=\(currentWordIndex) "
            + "read=\(readThroughPhraseIndex) active=\(activePhraseIndex) scrollChar=\(scrollCharacterIndex)"
        )
        _ = result.isFinal
    }

    private func syncPublishedAlignment() {
        readThroughPhraseIndex = aligner.readThroughPhraseIndex
        activePhraseIndex = aligner.activePhraseIndex
        scrollCharacterIndex = aligner.scrollCharacterIndex
        currentWordIndex = aligner.currentWordIndex

        if readThroughPhraseIndex > lastCompletedPhrase {
            lastCompletedPhrase = readThroughPhraseIndex
        }
    }

    /// Vocabulary hints so recognition locks onto the script faster.
    private func contextualStringsFromScript() -> [String] {
        var seen = Set<String>()
        var hints: [String] = []
        hints.reserveCapacity(120)
        for phrase in phrases {
            for word in ScriptAligner.normalize(phrase.text) {
                if seen.insert(word).inserted {
                    hints.append(word)
                    if hints.count >= 120 { return hints }
                }
            }
        }
        return hints
    }
}
