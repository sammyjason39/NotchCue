# Top Notch

Native macOS teleprompter inspired by [Moody](https://moody.mjarosz.com/). Displays your script next to the camera (notch-aligned or floating), scrolls when you speak, and stays invisible during screen sharing.

*(Repo folder is still `NotchCue`; the shipped app is **Top Notch**.)*

See [docs/PRD.md](docs/PRD.md) for the Moody reference PRD.

**Product guides:** [agents.md](docs/agents.md) · [designs.md](docs/designs.md) · [features.md](docs/features.md) · [tasks.md](docs/tasks.md)

## Requirements

- macOS **14.7+**
- Apple Silicon or Intel Mac — `./Scripts/build-app.sh` produces a universal (arm64 + x86_64) binary
- Microphone (for voice-activated scrolling)

## Features

| Feature | Status |
|---------|--------|
| Notch-aligned prompter window | ✅ |
| Floating/resizable prompter window (position persists) | ✅ |
| Speech Sync — text scrolls and greys as you read | ✅ |
| One-click Start (session state gates duplicate launches) | ✅ |
| Pause when you stop speaking (silence hold) | ✅ |
| Manual continuous scroll mode | ✅ |
| Screen-share invisibility (`sharingType = .none`) | ✅ |
| Always on top, all Spaces, over fullscreen | ✅ |
| Built-in script editor + local storage | ✅ |
| Import / export scripts (`.txt`, `.md`) | ✅ |
| Voice calibration onboarding | ✅ |
| Countdown timer before start | ✅ |
| Voice level visual meter | ✅ |
| Hover pause + click pause | ✅ |
| Trackpad / mouse-wheel scroll over the prompter | ✅ |
| Shift + ↑/↓ nudge, ⌘ + ↑/↓ speed | ✅ |
| Microphone input device selection | ✅ |
| Multi-display picker | ✅ |
| Mirror / flip text for hardware teleprompters (floating mode) | ✅ |
| Presentation mode (hide editor while running) | ✅ |
| Screen-share privacy self-test | ✅ |
| On-device speech recognition (cloud fallback is opt-in) | ✅ |
| Text size / color / window size settings | ✅ |
| Mic sensitivity tuning | ✅ |

## Build & Run

```bash
# Debug build
swift build

# Release .app bundle
./Scripts/build-app.sh

# macOS installer (.dmg — drag Top Notch to Applications)
./Scripts/create-dmg.sh

# Open the app
open "dist/Top Notch.app"
```

## Verify logic (no Xcode required)

`verify-logic.swift` compiles the real `ScriptAligner` / `ScriptLayoutMap` sources and runs standalone assertions — no XCTest, no Xcode.

```bash
swift Scripts/verify-logic.swift
```

## Test (full Xcode)

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

## Continuous integration

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on `macos-14` for every push and pull request: `swift build`, `swift build -c release`, `swift test`, `swift Scripts/verify-logic.swift`, and `./Scripts/build-app.sh` (which compiles a universal arm64 + x86_64 binary and fails if either slice is missing). CI then confirms the bundle is universal with `lipo -archs`, confirms entitlements are signed in, and uploads the packaged `Top Notch.app` and DMG as build artifacts.

## Usage

1. Open **Top Notch** and complete **Voice Calibration** (or switch to Manual scroll mode). Calibration tunes the level meter and silence threshold; word matching uses Apple's speech recognition.
2. Write or paste your script in the editor and press **⌘S** to save. Import existing `.txt`/`.md` files with **File → Import Script…** and share with **File → Export Script…**.
3. Choose **Notch** or **Floating Window** display mode. On multi-monitor setups, pick the target screen in **Settings → Display**.
4. Click **Start Prompter** (or **⇧⌘R**) once — the button and menu stay disabled while permissions, countdown, and launch run. Countdown runs if enabled in Settings (default **0**).
5. Speak — in Speech Sync mode completed **lines** turn grey, the active line shows a grey spoken prefix, and the view snaps to the next line when you finish a line. Scroll holds when you pause. Status shows **Matched line N of M** only when transcript words are actually aligning (not merely “voice detected”). Hover the prompter to pause, click to hold, **Shift + ↑/↓** to nudge, **⌘ + ↑/↓** to change speed, scroll-wheel/trackpad over the panel to reposition.
6. Press **⌘.** or **Stop** to end the session.

**Quick Speech Sync check:** paste the three-line script in `docs/TESTING.md`, start the prompter, and read each line aloud — each line should grey and scroll to the next before you continue.

### Extras in Settings

- **Microphone** — pick a specific input device, or follow the system default.
- **Hardware Teleprompter** — mirror horizontally / flip vertically (floating mode) for beam-splitter glass.
- **Presentation** — hide the editor window while the prompter runs.
- **Privacy** — run the **Screen-Share Privacy Test** and toggle the opt-in cloud speech-recognition fallback (off by default; recognition is on-device).

## Privacy

- **Your scripts never leave your Mac.** They are stored locally in `~/Library/Application Support/Top Notch/Scripts/` and are never uploaded anywhere.
- **Speech Sync is on-device by default.** When your language has an on-device speech model, recognition runs entirely on your Mac and no audio leaves the machine.
- **Optional cloud fallback.** If on-device recognition isn't available for your language, Speech Sync stays off unless you explicitly enable the cloud fallback in **Settings → Privacy**. That fallback uses Apple's server-based speech recognition, which means audio is sent to Apple for transcription. It is off by default; with it off, Top Notch does not send audio off your Mac. You can always use Manual scroll mode to avoid speech recognition entirely.
- **Invisible while sharing.** The prompter panel is excluded from screen capture and screen sharing.

## Project layout

```
Sources/NotchCue/        SwiftUI + AppKit application
Resources/               Info.plist, entitlements
Scripts/                 build-app.sh, verify-logic.swift
Tests/                   XCTest suite (requires full Xcode)
.github/workflows/ci.yml macOS GitHub Actions pipeline
docs/PRD.md              Product requirements reference
dist/Top Notch.app       Built application (after build script)
dist/Top-Notch-*.dmg     Styled installer (after create-dmg.sh)
```

## License

MIT — use freely for personal and commercial projects.
