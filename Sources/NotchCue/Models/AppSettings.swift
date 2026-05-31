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

    var textColor: Color {
        Color(hex: textColorHex) ?? .white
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
