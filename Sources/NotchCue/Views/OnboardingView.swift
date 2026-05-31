import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var step = 0
    @State private var silenceDone = false
    @State private var status = "We'll learn your voice in two quick steps."

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Voice Calibration")
                .font(.largeTitle.bold())

            Text(status)
                .foregroundStyle(.secondary)

            VoiceInputPanel()
                .environmentObject(appState)

            progressSteps

            HStack {
                if step == 0 {
                    Button("Start") {
                        Task { await beginSilenceStep() }
                    }
                    .keyboardShortcut(.defaultAction)
                } else if step == 1 {
                    Button("Capture Silence (3s)") {
                        captureSilence()
                    }
                    .disabled(silenceDone)
                } else if step == 2 {
                    Button("Capture Speech (3s)") {
                        captureSpeech()
                    }
                } else {
                    Button("Done") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }

                Spacer()

                Button("Skip") {
                    appState.settings.scrollMode = .manual
                    dismiss()
                }
            }
        }
        .padding(28)
        .frame(width: 520)
        .onAppear {
            Task { await appState.ensureVoiceListening() }
        }
        .onDisappear {
            if !appState.isPrompterActive {
                // Keep mic running for main window voice bar
                Task { await appState.ensureVoiceListening() }
            }
        }
    }

    private var progressSteps: some View {
        VStack(alignment: .leading, spacing: 8) {
            stepRow(number: 1, title: "Measure silence", done: step > 1)
            stepRow(number: 2, title: "Speak naturally", done: step > 2)
            stepRow(number: 3, title: "Ready to present", done: step > 3)
        }
    }

    private func stepRow(number: Int, title: String, done: Bool) -> some View {
        HStack {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? .green : .secondary)
            Text("\(number). \(title)")
        }
    }

    private func beginSilenceStep() async {
        let mic = await appState.voiceMonitor.requestPermission()
        let speech = await appState.speechSync.requestSpeechPermission()
        guard mic, speech else {
            status = appState.voiceMonitor.errorMessage
                ?? appState.speechSync.errorMessage
                ?? "Microphone and speech recognition required."
            return
        }
        appState.voiceMonitor.startMonitoring()
        step = 1
        status = "Stay quiet for 3 seconds so we can measure background noise."
    }

    private func captureSilence() {
        appState.voiceMonitor.beginCalibrationSilence()
        silenceDone = true
        status = "Listening…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            _ = appState.voiceMonitor.finishCalibration(settings: appState.settings)
            step = 2
            status = "Read a sentence aloud for 3 seconds."
        }
    }

    private func captureSpeech() {
        appState.voiceMonitor.beginCalibrationSpeech()
        status = "Speak now…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            let done = appState.voiceMonitor.finishCalibration(settings: appState.settings)
            step = done ? 3 : 2
            status = done ? "Calibration complete. Voice scrolling is ready." : "Try speaking a bit louder."
        }
    }
}
