import AVFoundation
import Foundation
import Speech

@MainActor
final class SpeechSyncService: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var phrases: [ScriptAligner.Phrase] = []
    @Published private(set) var readThroughPhraseIndex = -1
    @Published private(set) var activePhraseIndex = 0
    @Published private(set) var scrollCharacterIndex = 0
    @Published private(set) var currentWordIndex = 0
    @Published private(set) var isActive = false
    @Published private(set) var speechAuthorized = false
    @Published private(set) var errorMessage: String?

    private var aligner = ScriptAligner()
    private var layoutMap = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
    private var scriptText = ""
    private var recognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var lastCompletedPhrase = -1
    private var locale: Locale = .current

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

    func start(locale: Locale = .current) {
        stop()
        self.locale = locale
        beginRecognition()
    }

    func appendAudioBuffer(_ buffer: AVAudioPCMBuffer) {
        recognitionRequest?.append(buffer)
    }

    func stop() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isActive = false
    }

    func targetScrollOffset(maxOffset: CGFloat) -> CGFloat {
        let raw = layoutMap.scrollOffset(forPhraseStartCharacter: scrollCharacterIndex, in: scriptText)
        return min(max(0, raw), max(0, maxOffset))
    }

    private func beginRecognition() {
        guard speechAuthorized else {
            errorMessage = "Speech recognition not authorized."
            return
        }

        recognizer = SFSpeechRecognizer(locale: locale)
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognizer unavailable for this language."
            return
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        recognitionRequest = request
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.handleTranscript(result.bestTranscription.formattedString, isFinal: result.isFinal)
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
        errorMessage = nil
    }

    private func scheduleRecognitionRestart() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.isActive else { return }
            self.beginRecognition()
        }
    }

    private func handleTranscript(_ text: String, isFinal: Bool) {
        transcript = text
        aligner.align(transcript: text)

        readThroughPhraseIndex = aligner.readThroughPhraseIndex
        activePhraseIndex = aligner.activePhraseIndex
        scrollCharacterIndex = aligner.scrollCharacterIndex
        currentWordIndex = aligner.currentWordIndex

        if readThroughPhraseIndex > lastCompletedPhrase {
            lastCompletedPhrase = readThroughPhraseIndex
        }

        _ = isFinal
    }
}
