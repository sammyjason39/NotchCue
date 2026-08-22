import SwiftUI

/// Live microphone level bar — shows input volume, threshold, and whether voice is detected.
struct VoiceInputPanel: View {
    @EnvironmentObject private var appState: AppState

    var compact: Bool = false

    private var monitor: VoiceMonitor { appState.voiceMonitor }
    private var settings: AppSettings { appState.settings }
    private var threshold: Double { settings.effectiveSpeechThreshold() }
    private var speech: SpeechSyncService { appState.speechSync }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            header
            levelBar
            footer
        }
        .padding(compact ? 8 : 14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(borderColor, lineWidth: 1)
        )
        .onAppear {
            Task { await appState.ensureVoiceListening() }
        }
    }

    private var borderColor: Color {
        if settings.scrollMode == .voice, speech.hasMatchedScript { return .green.opacity(0.6) }
        if settings.scrollMode == .voice, speech.hasTranscript { return .cyan.opacity(0.5) }
        if monitor.isSpeaking { return .green.opacity(0.4) }
        if monitor.isRunning { return Color.primary.opacity(0.08) }
        return Color.orange.opacity(0.4)
    }

    @ViewBuilder
    private var header: some View {
        HStack {
            Label("Microphone", systemImage: "mic.fill")
                .font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(monitor.isSpeaking ? .green : .primary)

            Spacer()

            if monitor.isRunning {
                statusPill
            } else {
                Button("Start listening") {
                    Task { await appState.ensureVoiceListening() }
                }
                .controlSize(.small)
            }
        }
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusColor)
                .frame(width: 7, height: 7)
            Text(statusLabel)
                .font(.caption.weight(.medium))
                .foregroundStyle(statusColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(statusColor.opacity(0.12)))
    }

    private var statusColor: Color {
        if settings.scrollMode == .voice, speech.hasMatchedScript { return .green }
        if settings.scrollMode == .voice, speech.hasTranscript { return .cyan }
        if monitor.isSpeaking { return .green }
        return .secondary
    }

    private var statusLabel: String {
        if settings.scrollMode == .voice, appState.isPrompterActive {
            if speech.hasMatchedScript {
                let current = speech.activePhraseIndex + 1
                let total = max(1, speech.phrases.count)
                return "Matched line \(current) of \(total)"
            }
            if speech.hasTranscript {
                return "Listening — matching words…"
            }
            return "Read script aloud…"
        }
        return monitor.isSpeaking ? "Voice detected" : "Listening…"
    }

    private var levelBar: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let fillW = w * monitor.displayLevel(threshold: threshold, settings: settings)
            let markerX = w * monitor.thresholdMarker(threshold: threshold, settings: settings)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: monitor.isSpeaking
                                ? [Color.cyan, Color.green]
                                : [Color.blue.opacity(0.5), Color.cyan.opacity(0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(compact ? 6 : 8, fillW))
                    .animation(.easeOut(duration: 0.06), value: fillW)

                Rectangle()
                    .fill(Color.orange.opacity(0.85))
                    .frame(width: 2, height: geo.size.height + 4)
                    .offset(x: markerX - 1)
                    .help("Speech threshold — bar must pass this line to scroll")

                if fillW > 12 {
                    Circle()
                        .fill(.white.opacity(0.9))
                        .frame(width: compact ? 5 : 7, height: compact ? 5 : 7)
                        .offset(x: fillW - (compact ? 5 : 7))
                        .shadow(color: .cyan.opacity(0.8), radius: 4)
                }
            }
        }
        .frame(height: compact ? 14 : 22)
    }

    @ViewBuilder
    private var footer: some View {
        if compact {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 12) {
                    Text(monitor.inputDeviceName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    if settings.scrollMode == .voice {
                        Text("Speech Sync — finished lines turn grey and scroll forward")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    } else if !settings.voiceCalibrated {
                        Text("Auto-boost active — run Voice Setup to lock mic levels")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    }
                }

                Text(levelDebugText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)

                if let error = speech.errorMessage ?? monitor.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
        }
    }

    private var levelDebugText: String {
        let norm = monitor.normalizedLevel(settings: settings)
        let thr = threshold
        let gain = monitor.effectiveGain(settings: settings)
        if settings.scrollMode == .voice, appState.isPrompterActive {
            return String(
                format: "word %d · line %d/%d · gain %.0f× · “%@”",
                speech.currentWordIndex,
                speech.activePhraseIndex + 1,
                max(1, speech.phrases.count),
                gain,
                truncatedTranscript
            )
        }
        return String(format: "level %.3f · threshold %.3f · gain %.0f×", norm, thr, gain)
    }

    private var truncatedTranscript: String {
        let t = speech.transcript
        if t.count <= 40 { return t }
        return "…" + t.suffix(40)
    }
}

/// Compact bar for the floating prompter overlay.
struct PrompterVoiceBar: View {
    @ObservedObject var monitor: VoiceMonitor
    let threshold: Double
    let settings: AppSettings
    var isSynced: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: monitor.isSpeaking ? "mic.fill" : "mic")
                .font(.caption2)
                .foregroundStyle(isSynced ? .green : (monitor.isSpeaking ? .green : .white.opacity(0.7)))

            GeometryReader { geo in
                let fillW = geo.size.width * monitor.displayLevel(threshold: threshold, settings: settings)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.15))
                    Capsule()
                        .fill(isSynced || monitor.isSpeaking ? Color.green : Color.cyan)
                        .frame(width: max(4, fillW))
                    Rectangle()
                        .fill(Color.orange)
                        .frame(width: 1.5)
                        .offset(x: geo.size.width * monitor.thresholdMarker(threshold: threshold, settings: settings))
                }
            }
        }
        .frame(width: 72, height: 12)
        .help(isSynced ? "Script matched — scrolling" : (monitor.isSpeaking ? "Voice detected" : "Speak to cross the orange line"))
    }
}
