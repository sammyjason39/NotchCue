import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    @State private var showPrivacyTest = false
    @State private var displayOptions: [DisplayOption] = []

    private let colorOptions = ["#FFFFFF", "#FFFF00", "#00FF88", "#66CCFF", "#FF8866"]

    var body: some View {
        Form {
            Section("Prompter Appearance") {
                HStack {
                    Text("Text size")
                    Slider(value: $appState.settings.textSize, in: 12...36, step: 1)
                    Text("\(Int(appState.settings.textSize)) pt")
                        .monospacedDigit()
                        .frame(width: 48)
                }

                Picker("Text color", selection: $appState.settings.textColorHex) {
                    ForEach(colorOptions, id: \.self) { hex in
                        HStack {
                            Circle()
                                .fill(Color(hex: hex) ?? .white)
                                .frame(width: 14, height: 14)
                            Text(hex)
                        }
                        .tag(hex)
                    }
                }

                HStack {
                    Text("Window width")
                    Slider(value: $appState.settings.prompterWidth, in: 280...800, step: 10)
                    Text("\(Int(appState.settings.prompterWidth))")
                        .monospacedDigit()
                        .frame(width: 40)
                }

                HStack {
                    Text("Window height")
                    Slider(value: $appState.settings.prompterHeight, in: 80...400, step: 10)
                    Text("\(Int(appState.settings.prompterHeight))")
                        .monospacedDigit()
                        .frame(width: 40)
                }

                Toggle("Show voice level meter", isOn: $appState.settings.showVoiceMeter)
            }

            Section("Display") {
                Picker("Prompter display", selection: $appState.settings.selectedDisplayNumber) {
                    Text("Automatic (active display)").tag(DisplaySelection.automaticID)
                    ForEach(displayOptions) { option in
                        Text(option.name).tag(option.id)
                    }
                }
                Text("Choose which screen the prompter opens on. If that display is disconnected, Top Notch falls back to the main display.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Hardware Teleprompter") {
                Toggle("Mirror horizontally (beam-splitter glass)", isOn: $appState.settings.mirrorHorizontal)
                Toggle("Flip vertically", isOn: $appState.settings.mirrorVertical)
                Text("Mirroring lets reflected teleprompter glass read correctly. It applies only in Floating mode; the notch view is never mirrored.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Presentation") {
                Toggle("Hide editor window while prompter runs", isOn: $appState.settings.presentationMode)
                Text("Keeps only the prompter on screen. Menu commands still work: Stop (⌘.), speed (⌘↑ / ⌘↓), and scroll (⇧↑ / ⇧↓).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Scrolling") {
                HStack {
                    Text("Default speed")
                    Slider(value: $appState.settings.scrollSpeed, in: 0.2...3, step: 0.1)
                    Text(String(format: "%.1fx", appState.settings.scrollSpeed))
                        .monospacedDigit()
                }

                Stepper("Countdown: \(appState.settings.countdownSeconds)s", value: $appState.settings.countdownSeconds, in: 0...10)

                HStack {
                    Text("Mic sensitivity")
                    Slider(value: $appState.settings.micSensitivity, in: 0.5...2, step: 0.1)
                    Text(String(format: "%.1f", appState.settings.micSensitivity))
                        .monospacedDigit()
                }
            }

            Section("Microphone") {
                Picker("Input device", selection: Binding(
                    get: { appState.settings.selectedInputDeviceUID },
                    set: { uid in
                        appState.voiceMonitor.selectInputDevice(uid: uid, settings: appState.settings)
                    }
                )) {
                    Text("System default").tag("")
                    ForEach(appState.voiceMonitor.availableInputDevices) { device in
                        Text(device.name).tag(device.uid)
                    }
                }

                HStack {
                    Text("Active input")
                    Spacer()
                    Text(appState.voiceMonitor.inputDeviceName)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .font(.caption)
            }

            Section("Voice Calibration") {
                HStack {
                    Text(appState.settings.voiceCalibrated ? "Calibrated" : "Not calibrated")
                        .foregroundStyle(appState.settings.voiceCalibrated ? .green : .orange)
                    Spacer()
                    Button("Recalibrate") {
                        appState.settings.resetCalibration()
                        appState.showOnboarding = true
                    }
                }

                Text("Calibration tunes the input level meter and the silence threshold for your mic and room. It does not change how words are recognized — Speech Sync uses Apple’s on-device speech recognition to match what you say to the script.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Privacy") {
                Text("Scripts are stored locally in Application Support. The prompter window uses private screen sharing — it is hidden from recordings and screen shares.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Allow cloud speech recognition fallback", isOn: $appState.settings.allowServerSpeechRecognition)
                Text("Speech Sync runs on-device by default. Enable this only if on-device recognition is unavailable for your language; when on, audio may be sent to Apple for recognition.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Run Screen-Share Privacy Test…") {
                    showPrivacyTest = true
                }
                Text("Verify the prompter stays hidden from Zoom, FaceTime, and screen recordings on your Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460)
        .sheet(isPresented: $showPrivacyTest) {
            PrivacySelfTestView()
                .environmentObject(appState)
        }
        .onAppear {
            appState.voiceMonitor.refreshInputDevices()
            displayOptions = DisplaySelection.options(from: NSScreen.screens)
        }
        .onChange(of: appState.settings.selectedDisplayNumber) { _, _ in
            appState.windowManager.updateFrame(settings: appState.settings)
        }
        .onChange(of: appState.settings.prompterWidth) { _, _ in
            appState.windowManager.updateFrame(settings: appState.settings)
        }
        .onChange(of: appState.settings.prompterHeight) { _, _ in
            appState.windowManager.updateFrame(settings: appState.settings)
        }
        .onChange(of: appState.settings.displayMode) { _, _ in
            appState.windowManager.updateFrame(settings: appState.settings)
        }
    }
}
