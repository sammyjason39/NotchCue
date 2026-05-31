import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationSplitView {
            ScriptListView()
                .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 280)
        } detail: {
            ScriptEditorView()
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if appState.isPrompterActive {
                    Button("Stop") {
                        appState.stopPrompter()
                    }
                    .keyboardShortcut(".", modifiers: [.command])
                } else {
                    Button {
                        appState.startPrompter()
                    } label: {
                        if appState.isLaunching {
                            Text("Starting…")
                        } else {
                            Text("Start Prompter")
                        }
                    }
                    .disabled(appState.isLaunching || appState.isCountingDown)
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                }
            }
        }
        .sheet(isPresented: $appState.showOnboarding) {
            OnboardingView()
                .environmentObject(appState)
        }
        .overlay {
            if appState.isCountingDown {
                CountdownOverlayView(value: appState.countdownValue)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            appState.stopPrompter()
        }
    }
}

struct ScriptListView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        List(selection: Binding(
            get: { appState.selectedScript?.id },
            set: { id in
                if let id, let script = appState.scripts.first(where: { $0.id == id }) {
                    appState.selectScript(script)
                }
            }
        )) {
            Section("Scripts") {
                ForEach(appState.scripts) { script in
                    Text(script.title)
                        .tag(script.id)
                }
                .onDelete { offsets in
                    Task {
                        for index in offsets {
                            await appState.deleteScript(appState.scripts[index])
                        }
                    }
                }
            }
        }
        .navigationTitle("NotchCue")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await appState.createScript() }
                } label: {
                    Label("New Script", systemImage: "plus")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Text(appState.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(8)
        }
    }
}
