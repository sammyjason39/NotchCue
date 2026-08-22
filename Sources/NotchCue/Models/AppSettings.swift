import Foundation
import SwiftUI

enum PrompterDisplayMode: String, Codable, CaseIterable, Identifiable {
    case notch
    case floating

    var id: String { rawValue }

    var label: String {
        switch self {
        case .notch: return "Notch"
        case .floating: return "Floating Window"
        }
    }
}

enum ScrollMode: String, Codable, CaseIterable, Identifiable {
    case voice
    case manual

    var id: String { rawValue }

    var label: String {
        switch self {
        case .voice: return "Speech Sync"
        case .manual: return "Manual"
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Keys {
        static let displayMode = "displayMode"
        static let scrollMode = "scrollMode"
        static let scrollSpeed = "scrollSpeed"
        static let textSize = "textSize"
        static let textColorHex = "textColorHex"
        static let prompterWidth = "prompterWidth"
        static let prompterHeight = "prompterHeight"
        static let floatingX = "floatingX"
        static let floatingY = "floatingY"
        static let micSensitivity = "micSensitivity"
        static let speechThreshold = "speechThreshold"
        static let noiseFloor = "noiseFloor"
        static let countdownSeconds = "countdownSeconds"
        static let voiceCalibrated = "voiceCalibrated"
        static let showVoiceMeter = "showVoiceMeter"
        static let selectedScriptID = "selectedScriptID"
        static let inputGain = "inputGain"
        static let speechPeak = "speechPeak"
        static let allowServerSpeechRecognition = "allowServerSpeechRecognition"
        static let selectedInputDeviceUID = "selectedInputDeviceUID"
        static let mirrorHorizontal = "mirrorHorizontal"
        static let mirrorVertical = "mirrorVertical"
        static let presentationMode = "presentationMode"
        static let selectedDisplayNumber = "selectedDisplayNumber"
    }

    @Published var displayMode: PrompterDisplayMode {
        didSet { persist() }
    }
    @Published var scrollMode: ScrollMode {
        didSet { persist() }
    }
    @Published var scrollSpeed: Double {
        didSet { persist() }
    }
    @Published var textSize: Double {
        didSet { persist() }
    }
    @Published var textColorHex: String {
        didSet { persist() }
    }
    @Published var prompterWidth: Double {
        didSet { persist() }
    }
    @Published var prompterHeight: Double {
        didSet { persist() }
    }
    @Published var floatingOriginX: Double {
        didSet { persist() }
    }
    @Published var floatingOriginY: Double {
        didSet { persist() }
    }
    @Published var micSensitivity: Double {
        didSet { persist() }
    }
    @Published var speechThreshold: Double {
        didSet { persist() }
    }
    @Published var noiseFloor: Double {
        didSet { persist() }
    }
    @Published var countdownSeconds: Int {
        didSet { persist() }
    }
    @Published var voiceCalibrated: Bool {
        didSet { persist() }
    }
    @Published var showVoiceMeter: Bool {
        didSet { persist() }
    }
    @Published var selectedScriptID: UUID? {
        didSet { persist() }
    }
    @Published var inputGain: Double {
        didSet { persist() }
    }
    @Published var speechPeak: Double {
        didSet { persist() }
    }
    /// Off by default: Speech Sync stays on-device (private). When on-device
    /// recognition is unavailable for the language, the user may opt in to
    /// Apple's server-based recognition, which sends audio off the machine.
    @Published var allowServerSpeechRecognition: Bool {
        didSet { persist() }
    }
    /// Persisted Core Audio device UID for the chosen microphone. Empty string
    /// means "follow the system default input", which is the out-of-box state.
    @Published var selectedInputDeviceUID: String {
        didSet { persist() }
    }
    /// Mirror the prompter text horizontally for beam-splitter teleprompter
    /// glass. Only takes effect in floating mode (hardware rigs use the floating
    /// window over the glass); see `effectiveMirrorHorizontal`.
    @Published var mirrorHorizontal: Bool {
        didSet { persist() }
    }
    /// Flip the prompter text vertically for rigs whose mirror inverts top/bottom.
    /// Only takes effect in floating mode; see `effectiveMirrorVertical`.
    @Published var mirrorVertical: Bool {
        didSet { persist() }
    }
    /// Hide the main editor window while the prompter is running. Menu commands
    /// (Stop, speed) stay usable because they are app-level shortcuts.
    @Published var presentationMode: Bool {
        didSet { persist() }
    }
    /// Core Graphics display number the prompter should open on. `0` means
    /// "automatic" — follow the active/main display. Unknown numbers fall back
    /// to the main display, so unplugging a screen never strands the prompter.
    @Published var selectedDisplayNumber: Int {
        didSet { persist() }
    }

    var textColor: Color {
        Color(hex: textColorHex) ?? .white
    }

    /// Mirroring is a hardware-teleprompter concern and only applies to the
    /// floating window, never the notch placement.
    var effectiveMirrorHorizontal: Bool {
        mirrorHorizontal && displayMode == .floating
    }

    var effectiveMirrorVertical: Bool {
        mirrorVertical && displayMode == .floating
    }

    private let defaults = UserDefaults.standard

    init() {
        displayMode = PrompterDisplayMode(rawValue: defaults.string(forKey: Keys.displayMode) ?? "") ?? .notch
        scrollMode = ScrollMode(rawValue: defaults.string(forKey: Keys.scrollMode) ?? "") ?? .voice
        scrollSpeed = defaults.object(forKey: Keys.scrollSpeed) as? Double ?? 1.0
        textSize = defaults.object(forKey: Keys.textSize) as? Double ?? 18
        textColorHex = defaults.string(forKey: Keys.textColorHex) ?? "#FFFFFF"
        prompterWidth = defaults.object(forKey: Keys.prompterWidth) as? Double ?? 420
        prompterHeight = defaults.object(forKey: Keys.prompterHeight) as? Double ?? 120
        floatingOriginX = defaults.object(forKey: Keys.floatingX) as? Double ?? 200
        floatingOriginY = defaults.object(forKey: Keys.floatingY) as? Double ?? 200
        micSensitivity = defaults.object(forKey: Keys.micSensitivity) as? Double ?? 1.0
        speechThreshold = defaults.object(forKey: Keys.speechThreshold) as? Double ?? 0.04
        noiseFloor = defaults.object(forKey: Keys.noiseFloor) as? Double ?? 0.015
        inputGain = defaults.object(forKey: Keys.inputGain) as? Double ?? 1.0
        speechPeak = defaults.object(forKey: Keys.speechPeak) as? Double ?? 0.25
        countdownSeconds = defaults.object(forKey: Keys.countdownSeconds) as? Int ?? 0
        allowServerSpeechRecognition = defaults.bool(forKey: Keys.allowServerSpeechRecognition)
        selectedInputDeviceUID = defaults.string(forKey: Keys.selectedInputDeviceUID) ?? ""
        mirrorHorizontal = defaults.bool(forKey: Keys.mirrorHorizontal)
        mirrorVertical = defaults.bool(forKey: Keys.mirrorVertical)
        presentationMode = defaults.bool(forKey: Keys.presentationMode)
        selectedDisplayNumber = defaults.integer(forKey: Keys.selectedDisplayNumber)
        voiceCalibrated = defaults.bool(forKey: Keys.voiceCalibrated)
        showVoiceMeter = defaults.object(forKey: Keys.showVoiceMeter) as? Bool ?? true
        if let idString = defaults.string(forKey: Keys.selectedScriptID),
           let id = UUID(uuidString: idString) {
            selectedScriptID = id
        } else {
            selectedScriptID = nil
        }

        // One-time reset: old builds stored thresholds ~1000× too high (no inputGain key)
        let hasInputGain = defaults.object(forKey: Keys.inputGain) != nil
        if voiceCalibrated && !hasInputGain {
            voiceCalibrated = false
            speechThreshold = 0.04
            noiseFloor = 0.015
            inputGain = 1.0
            speechPeak = 0.25
        }
    }

    func resetCalibration() {
        speechThreshold = 0.04
        noiseFloor = 0.015
        inputGain = 1.0
        speechPeak = 0.25
        voiceCalibrated = false
    }

    func applyCalibration(speechPeakNorm: Double, silenceNorm: Double) {
        noiseFloor = max(0.000_001, silenceNorm * 1.2)
        self.speechPeak = max(speechPeakNorm, 0.1)
        speechThreshold = noiseFloor + (speechPeakNorm - noiseFloor) * 0.38
        voiceCalibrated = true
    }

    func effectiveSpeechThreshold() -> Double {
        if voiceCalibrated {
            let base = noiseFloor + max(0, speechPeak - noiseFloor) * 0.38
            return base / max(0.5, micSensitivity)
        }
        // Before calibration: permissive threshold in normalized space
        return 0.05 / max(0.5, micSensitivity)
    }

    private func persist() {
        defaults.set(displayMode.rawValue, forKey: Keys.displayMode)
        defaults.set(scrollMode.rawValue, forKey: Keys.scrollMode)
        defaults.set(scrollSpeed, forKey: Keys.scrollSpeed)
        defaults.set(textSize, forKey: Keys.textSize)
        defaults.set(textColorHex, forKey: Keys.textColorHex)
        defaults.set(prompterWidth, forKey: Keys.prompterWidth)
        defaults.set(prompterHeight, forKey: Keys.prompterHeight)
        defaults.set(floatingOriginX, forKey: Keys.floatingX)
        defaults.set(floatingOriginY, forKey: Keys.floatingY)
        defaults.set(micSensitivity, forKey: Keys.micSensitivity)
        defaults.set(speechThreshold, forKey: Keys.speechThreshold)
        defaults.set(noiseFloor, forKey: Keys.noiseFloor)
        defaults.set(countdownSeconds, forKey: Keys.countdownSeconds)
        defaults.set(voiceCalibrated, forKey: Keys.voiceCalibrated)
        defaults.set(showVoiceMeter, forKey: Keys.showVoiceMeter)
        defaults.set(selectedScriptID?.uuidString, forKey: Keys.selectedScriptID)
        defaults.set(inputGain, forKey: Keys.inputGain)
        defaults.set(speechPeak, forKey: Keys.speechPeak)
        defaults.set(allowServerSpeechRecognition, forKey: Keys.allowServerSpeechRecognition)
        defaults.set(selectedInputDeviceUID, forKey: Keys.selectedInputDeviceUID)
        defaults.set(mirrorHorizontal, forKey: Keys.mirrorHorizontal)
        defaults.set(mirrorVertical, forKey: Keys.mirrorVertical)
        defaults.set(presentationMode, forKey: Keys.presentationMode)
        defaults.set(selectedDisplayNumber, forKey: Keys.selectedDisplayNumber)
    }
}

extension Color {
    init?(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        let r = Double((value & 0xFF0000) >> 16) / 255
        let g = Double((value & 0x00FF00) >> 8) / 255
        let b = Double(value & 0x0000FF) / 255
        self.init(red: r, green: g, blue: b)
    }

    var hexString: String {
        guard let components = NSColor(self).usingColorSpace(.sRGB)?.cgColor.components, components.count >= 3 else {
            return "#FFFFFF"
        }
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
