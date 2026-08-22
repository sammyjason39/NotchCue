import AVFoundation
import Foundation

@MainActor
final class VoiceMonitor: ObservableObject {
    @Published private(set) var level: Double = 0
    @Published private(set) var rawLevel: Double = 0
    @Published private(set) var smoothedLevel: Double = 0
    @Published private(set) var isSpeaking = false
    @Published private(set) var isRunning = false
    @Published private(set) var permissionGranted = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var inputDeviceName: String = "Default microphone"
    /// Input devices the user can pick from in Settings. Refreshed on demand —
    /// the audio HAL has no cheap change notification we depend on here.
    @Published private(set) var availableInputDevices: [AudioInputDevice] = []

    private var engine = AVAudioEngine()
    private var calibrationSamples: [Double] = []
    private var calibrationMode: CalibrationPhase = .idle
    private var speechHangoverUntil: Date?
    private var sessionPeak: Double = 0.000_001
    private var pendingSilenceRaw: Double = 0

    /// Called for each audio buffer — used to feed speech recognition.
    var onAudioBuffer: ((AVAudioPCMBuffer) -> Void)?

    enum CalibrationPhase {
        case idle
        case silence
        case speech
    }

    /// Level after gain — used for threshold comparison and UI.
    func normalizedLevel(settings: AppSettings) -> Double {
        smoothedLevel * effectiveGain(settings: settings)
    }

    /// Live auto-boost for quiet mics until voice calibration completes.
    func effectiveGain(settings: AppSettings) -> Double {
        if settings.voiceCalibrated { return settings.inputGain }
        guard sessionPeak < 0.002 else { return settings.inputGain }
        return max(settings.inputGain, min(500_000, 0.15 / max(sessionPeak, 0.000_001)))
    }

    func displayLevel(threshold: Double, settings: AppSettings) -> Double {
        let norm = normalizedLevel(settings: settings)
        let ceiling = max(threshold * 2.5, settings.speechPeak * 1.1, 0.08)
        return min(1, norm / ceiling)
    }

    func thresholdMarker(threshold: Double, settings: AppSettings) -> Double {
        let ceiling = max(threshold * 2.5, settings.speechPeak * 1.1, 0.08)
        return min(0.95, max(0.05, threshold / ceiling))
    }

    func requestPermission() async -> Bool {
        if #available(macOS 14.0, *) {
            let granted = await AVAudioApplication.requestRecordPermission()
            permissionGranted = granted
            if !granted {
                errorMessage = "Microphone access denied. Enable it in System Settings → Privacy → Microphone."
            } else {
                refreshInputDeviceName()
            }
            return granted
        }

        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            permissionGranted = true
            refreshInputDeviceName()
            return true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            permissionGranted = granted
            if granted { refreshInputDeviceName() }
            else { errorMessage = "Microphone access denied. Enable it in System Settings → Privacy → Microphone." }
            return granted
        default:
            permissionGranted = false
            errorMessage = "Microphone access denied. Enable it in System Settings → Privacy → Microphone."
            return false
        }
    }

    func startMonitoring() {
        guard permissionGranted else {
            errorMessage = "Allow microphone access first."
            return
        }
        if isRunning { return }

        stopMonitoring()
        engine = AVAudioEngine()

        let input = engine.inputNode
        // Bind a specific input device before the graph is wired/started.
        // Accessing `inputNode` above has realized the underlying AUHAL unit.
        applySelectedInputDevice()
        let mixer = engine.mainMixerNode
        let output = engine.outputNode
        let format = input.outputFormat(forBus: 0)

        // macOS requires input wired into the graph or the tap reads silence
        engine.connect(input, to: mixer, format: format)
        engine.connect(mixer, to: output, format: mixer.outputFormat(forBus: 0))
        mixer.outputVolume = 0

        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            let (_, combined) = AudioLevelReader.levels(from: buffer)
            Task { @MainActor in
                self?.processLevel(combined)
            }
            self?.onAudioBuffer?(buffer)
        }

        refreshInputDeviceName()

        do {
            engine.prepare()
            try engine.start()
            isRunning = true
            errorMessage = nil
        } catch {
            errorMessage = "Could not start microphone: \(error.localizedDescription)"
            isRunning = false
        }
    }

    func stopMonitoring() {
        if engine.isRunning {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        isRunning = false
        level = 0
        rawLevel = 0
        smoothedLevel = 0
        isSpeaking = false
        speechHangoverUntil = nil
        sessionPeak = 0.000_001
    }

    /// Re-read the available input devices from the audio HAL. Cheap enough to
    /// call when the Settings pane appears or the picker is opened.
    func refreshInputDevices() {
        availableInputDevices = AudioInputDevices.available()
    }

    /// Change the active input device and restart the engine cleanly so the new
    /// device is bound and its tap reinstalled. Persists the choice (empty UID =
    /// system default). Safe to call whether or not monitoring is running.
    func selectInputDevice(uid: String, settings: AppSettings) {
        settings.selectedInputDeviceUID = uid
        refreshInputDevices()
        guard isRunning else {
            refreshInputDeviceName()
            return
        }
        stopMonitoring()
        startMonitoring()
    }

    /// Bind the engine's input node to the persisted device. A no-op (system
    /// default) when no device is selected or the saved device is unplugged.
    private func applySelectedInputDevice() {
        let uid = AppSettings.shared.selectedInputDeviceUID
        guard !uid.isEmpty else { return }

        let devices = AudioInputDevices.available()
        guard var deviceID = AudioInputDevices.deviceID(forUID: uid, in: devices) else {
            errorMessage = "Selected microphone isn’t connected. Using system default."
            return
        }
        guard let audioUnit = engine.inputNode.audioUnit else { return }

        let status = AudioUnitSetProperty(
            audioUnit,
            kAudioOutputUnitProperty_CurrentDevice,
            kAudioUnitScope_Global,
            0,
            &deviceID,
            UInt32(MemoryLayout<AudioDeviceID>.size)
        )
        if status != noErr {
            errorMessage = "Could not select that microphone (error \(status)). Using system default."
        }
    }

    func beginCalibrationSilence() {
        calibrationMode = .silence
        calibrationSamples.removeAll()
    }

    func beginCalibrationSpeech() {
        calibrationMode = .speech
        calibrationSamples.removeAll()
    }

    func finishCalibration(settings: AppSettings) -> Bool {
        guard !calibrationSamples.isEmpty else { return false }

        let peakRaw = calibrationSamples.max() ?? 0
        let averageRaw = calibrationSamples.reduce(0, +) / Double(calibrationSamples.count)

        switch calibrationMode {
        case .silence:
            pendingSilenceRaw = averageRaw
            settings.noiseFloor = 0.015
        case .speech:
            guard peakRaw > 0.000_000_001 else { return false }
            let target: Double = 0.25
            settings.inputGain = min(500_000, max(1, target / peakRaw))
            let silenceNorm = pendingSilenceRaw * settings.inputGain
            settings.noiseFloor = max(0.008, silenceNorm * 1.25)
            settings.speechPeak = target
            settings.speechThreshold = settings.noiseFloor + (target - settings.noiseFloor) * 0.38
            settings.voiceCalibrated = true
            calibrationMode = .idle
            return target > settings.noiseFloor * 1.4
        case .idle:
            break
        }
        calibrationMode = .idle
        return false
    }

    func updateSpeaking(threshold: Double, settings: AppSettings) {
        let norm = normalizedLevel(settings: settings)
        let above = norm > threshold
        if above {
            // Short hangover — covers word gaps, not full sentence pauses
            speechHangoverUntil = Date().addingTimeInterval(0.15)
            isSpeaking = true
        } else if let until = speechHangoverUntil, Date() < until {
            isSpeaking = true
        } else {
            isSpeaking = false
        }
        level = displayLevel(threshold: threshold, settings: settings)
    }

    /// 0 when silent, 0.2…1.0 when speaking — drives scroll speed in voice mode.
    func voiceScrollIntensity(settings: AppSettings) -> Double {
        guard isSpeaking else { return 0 }
        let norm = normalizedLevel(settings: settings)
        let threshold = settings.effectiveSpeechThreshold()
        let headroom = max(0.02, settings.speechPeak - threshold)
        let above = norm - threshold
        return min(1, max(0.2, above / headroom))
    }

    private func processLevel(_ combined: Double) {
        rawLevel = combined
        sessionPeak = max(sessionPeak * 0.995, combined)
        smoothedLevel = smoothedLevel * 0.5 + combined * 0.5

        if calibrationMode != .idle {
            calibrationSamples.append(combined)
            if calibrationSamples.count > 200 {
                calibrationSamples.removeFirst(calibrationSamples.count - 200)
            }
        }

        let settings = AppSettings.shared
        updateSpeaking(threshold: settings.effectiveSpeechThreshold(), settings: settings)
    }

    private func refreshInputDeviceName() {
        let uid = AppSettings.shared.selectedInputDeviceUID
        if !uid.isEmpty,
           let selected = AudioInputDevices.available().first(where: { $0.uid == uid }) {
            inputDeviceName = selected.name
            return
        }
        if let device = AVCaptureDevice.default(for: .audio) {
            inputDeviceName = device.localizedName
        } else {
            inputDeviceName = "System default input"
        }
    }
}
