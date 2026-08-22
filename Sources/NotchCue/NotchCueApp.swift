import SwiftUI

@main
struct TopNotchApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 720, minHeight: 520)
        }
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .importExport) {
                Button("Import Script…") {
                    appState.presentImportPanel()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Export Script…") {
                    appState.presentExportPanel()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }
            PrompterCommands(appState: appState)
        }

        Settings {
            SettingsView()
                .environmentObject(appState)
        }
    }
}

struct PrompterCommands: Commands {
    @ObservedObject var appState: AppState

    var body: some Commands {
        CommandMenu("Prompter") {
            Button("Start Prompter") {
                appState.startPrompter()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .disabled(!appState.canStartPrompter)

            Button("Stop Prompter") {
                appState.stopPrompter()
            }
            .keyboardShortcut(".", modifiers: [.command])

            Divider()

            Button("Increase Speed") {
                appState.adjustSpeed(by: 0.1)
            }
            .keyboardShortcut(.upArrow, modifiers: [.command])

            Button("Decrease Speed") {
                appState.adjustSpeed(by: -0.1)
            }
            .keyboardShortcut(.downArrow, modifiers: [.command])

            Button("Scroll Up") {
                appState.nudgeScroll(by: -40)
            }
            .keyboardShortcut(.upArrow, modifiers: .shift)

            Button("Scroll Down") {
                appState.nudgeScroll(by: 40)
            }
            .keyboardShortcut(.downArrow, modifiers: .shift)

            Divider()

            Toggle("Presentation Mode (Hide Editor)", isOn: $appState.settings.presentationMode)

            Toggle("Mirror Text (Hardware Prompter)", isOn: $appState.settings.mirrorHorizontal)
        }
    }
}
