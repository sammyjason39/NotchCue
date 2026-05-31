# NotchCue Test Checklist

Automated checks (run `./Scripts/verify-logic.swift` and `swift build`).

## Manual QA

- [ ] App launches from `dist/NotchCue.app`
- [ ] Welcome script loads on first run
- [ ] Create, edit, save, delete scripts
- [ ] Voice calibration completes (silence + speech steps)
- [ ] Notch mode positions prompter at top center of screen
- [ ] Floating mode: drag, resize, position persists
- [ ] Start prompter shows countdown (Settings → Countdown)
- [ ] Voice mode: text scrolls while speaking, pauses when silent
- [ ] Manual mode: text scrolls continuously at set speed
- [ ] Hover pauses scroll; pause button toggles hold
- [ ] Shift+↑/↓ nudges scroll during prompter session
- [ ] ⌘↑/↓ adjusts speed during prompter session
- [ ] Voice level meter animates with speech
- [ ] Settings: text size, color, window dimensions apply live
- [ ] Screen share test: prompter not visible to remote participants (FaceTime/Zoom share test)
- [ ] Prompter visible across Spaces and over fullscreen apps
- [ ] Microphone permission prompt appears when needed

## Build verification

```bash
swift build
swift Scripts/verify-logic.swift
./Scripts/build-app.sh
open dist/NotchCue.app
```
