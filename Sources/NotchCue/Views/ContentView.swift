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
                    .disabled(!appState.canStartPrompter)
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
        .background(MainWindowAccessor { window in
            appState.registerEditorWindow(window)
        })
    }
}

/// Captures the hosting NSWindow of the editor so presentation mode can hide and
/// restore it. Reads `view.window` on the next runloop tick because it isn't set
/// during `makeNSView`.
struct MainWindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async {
            if let window = view.window {
                onResolve(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                onResolve(window)
            }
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
        .navigationTitle("Top Notch")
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
