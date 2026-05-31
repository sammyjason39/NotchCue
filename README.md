# NotchCue

Native macOS teleprompter inspired by [Moody](https://moody.mjarosz.com/). Displays your script next to the camera (notch-aligned or floating), scrolls when you speak, and stays invisible during screen sharing.

See [docs/PRD.md](docs/PRD.md) for the Moody reference PRD.

**Product guides:** [agents.md](docs/agents.md) · [designs.md](docs/designs.md) · [features.md](docs/features.md) · [tasks.md](docs/tasks.md)

## Requirements

- macOS **14.7+**
- Apple Silicon or Intel Mac
- Microphone (for voice-activated scrolling)

## Features

| Feature | Status |
|---------|--------|
| Notch-aligned prompter window | ✅ |
| Floating/resizable prompter window | ✅ |
| Voice-activated scroll (pause when you pause) | ✅ |
| Manual continuous scroll mode | ✅ |
| Screen-share invisibility (`sharingType = .none`) | ✅ |
| Always on top, all Spaces, over fullscreen | ✅ |
| Built-in script editor + local storage | ✅ |
| Voice calibration onboarding | ✅ |
| Countdown timer before start | ✅ |
| Voice level visual meter | ✅ |
| Hover pause + click pause | ✅ |
| Shift + ↑/↓ scroll, speed in Settings | ✅ |
| Text size / color / window size settings | ✅ |
| Mic sensitivity tuning | ✅ |

## Build & Run

```bash
# Debug build
swift build

# Release .app bundle
./Scripts/build-app.sh

# Open the app
open dist/NotchCue.app
```

## Verify logic (no Xcode required)

```bash
swift Scripts/verify-logic.swift
```

## Usage

1. Open **NotchCue** and complete **Voice Calibration** (or switch to Manual scroll mode).
2. Write or paste your script in the editor. Press **⌘S** to save.
3. Choose **Notch** or **Floating Window** display mode.
4. Click **Start Prompter** (or **⇧⌘R**). Countdown runs if enabled in Settings.
5. Speak — text scrolls with your voice. Hover the prompter to pause.
6. Press **⌘.** or **Stop** to end the session.

## Privacy

Scripts are stored in `~/Library/Application Support/NotchCue/Scripts/`. Nothing is uploaded to the cloud. The prompter panel is excluded from screen capture and screen sharing.

## Project layout

```
Sources/NotchCue/     SwiftUI + AppKit application
Resources/            Info.plist, entitlements
Scripts/              build-app.sh, verify-logic.swift
Tests/                XCTest suite (requires full Xcode)
docs/PRD.md           Product requirements reference
dist/NotchCue.app     Built application (after build script)
```

## License

MIT — use freely for personal and commercial projects.
