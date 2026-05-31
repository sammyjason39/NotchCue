import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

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
            }

            Section("Privacy") {
                Text("Scripts are stored locally in Application Support. The prompter window uses private screen sharing — it is hidden from recordings and screen shares.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460)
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
