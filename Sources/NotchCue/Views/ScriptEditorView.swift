import SwiftUI

struct ScriptEditorView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Title", text: titleBinding)
                    .font(.title2.bold())
                Spacer()
                Button("Save") {
                    Task { await appState.saveCurrentScript() }
                }
                .keyboardShortcut("s", modifiers: [.command])
            }

            TextEditor(text: bodyBinding)
                .font(.system(size: appState.settings.textSize))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VoiceInputPanel()
                .environmentObject(appState)

            HStack(spacing: 12) {
                if appState.isPrompterActive {
                    Button(role: .destructive) {
                        appState.stopPrompter()
                    } label: {
                        Label("Stop Prompter", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.large)
                } else {
                    Button {
                        appState.startPrompter()
                    } label: {
                        Label(
                            appState.isLaunching ? "Starting…" : "Start Prompter",
                            systemImage: "play.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .disabled(appState.isLaunching || appState.isCountingDown)
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                }

                PrompterControlBar()
            }
        }
        .padding()
        .navigationSubtitle(appState.selectedScript?.updatedAt.formatted() ?? "")
    }

    private var titleBinding: Binding<String> {
        Binding(
            get: { appState.selectedScript?.title ?? "" },
            set: { newValue in
                guard var script = appState.selectedScript else { return }
                script.title = newValue
                appState.selectedScript = script
            }
        )
    }

    private var bodyBinding: Binding<String> {
        Binding(
            get: { appState.selectedScript?.body ?? "" },
            set: { newValue in
                guard var script = appState.selectedScript else { return }
                script.body = newValue
                appState.selectedScript = script
            }
        )
    }
}

struct PrompterControlBar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 16) {
            Picker("Mode", selection: $appState.settings.displayMode) {
                ForEach(PrompterDisplayMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)

            Picker("Scroll", selection: $appState.settings.scrollMode) {
                ForEach(ScrollMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)

            HStack {
                Text("Speed")
                Slider(value: $appState.settings.scrollSpeed, in: 0.2...3, step: 0.1)
                    .frame(width: 120)
                Text(String(format: "%.1fx", appState.settings.scrollSpeed))
                    .monospacedDigit()
                    .frame(width: 36)
            }

            Spacer()

            Button {
                appState.showOnboarding = true
            } label: {
                Label("Voice Setup", systemImage: "waveform")
            }
        }
    }
}
