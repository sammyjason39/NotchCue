# NotchCue Test Checklist

NotchCue ships with three automated layers plus a manual QA pass. Automated layers run in [CI](../.github/workflows/ci.yml) on every push and pull request; the manual pass below covers everything that needs a real Mac, microphone, camera, and a screen-share peer.

## Automated checks

```bash
swift build                                                   # debug build
swift build -c release                                        # release build
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  swift test                                                  # XCTest suite (needs full Xcode)
swift Scripts/verify-logic.swift                              # standalone aligner/layout assertions (no Xcode)
./Scripts/build-app.sh                                        # package + ad-hoc sign dist/NotchCue.app
codesign -d --entitlements - dist/NotchCue.app               # confirm audio-input entitlement is signed in
```

`verify-logic.swift` compiles the real `ScriptAligner` / `ScriptLayoutMap` and asserts alignment, monotonic progress, recognition restart, ASR substitution, contraction parity, normalization, and layout offsets. The XCTest suite adds `ScriptAlignerTests`, `ScrollBehaviorTests`, `ScriptIOTests`, `AudioInputDeviceTests`, and `ReleaseFeatureTests`.

## Manual QA

Run on a notch Mac when possible; use a non-notch Mac (or an external display) to confirm floating-mode fallbacks.

### Permissions & first run
- [ ] First launch shows the welcome script
- [ ] Microphone permission prompt appears before the first voice session
- [ ] Speech Recognition permission prompt appears for Speech Sync
- [ ] Denying a permission shows a clear, non-blocking message (Manual mode still works)
- [ ] Voice calibration completes (silence + speech steps); copy states it tunes the meter/silence threshold, not word recognition

### Scripts & content
- [ ] Create, edit, save (⌘S), and delete scripts
- [ ] Deleting the last script restores the welcome script
- [ ] **Import** a `.txt` file → title is the filename, body matches
- [ ] **Import** a `.md` file whose first line is `# Heading` → title is the heading, body preserved
- [ ] **Export** a script as `.txt` (body verbatim) and `.md` (heading prefixed when missing)
- [ ] Imported/exported files never leave the local file system; library still lives in Application Support

### Speech Sync (voice mode)
- [ ] **Acceptance script** (three lines): speak each line → it greys → view scrolls to the next line before you continue
  ```text
  First sentence is here.
  Second sentence should appear next.
  Third sentence is the final test.
  ```
- [ ] Read a 10-sentence test script aloud → completed sentences grey out, active sentence stays readable
- [ ] View scrolls so the active sentence sits in the readable zone (phrase advance > 95% on the test script)
- [ ] Word-level greying advances within the active sentence
- [ ] Phrase indicator in the voice panel advances
- [ ] Recognition restart mid-session does not lose progress (keep reading after a pause)
- [ ] On-device recognition is used by default; cloud fallback only engages when the opt-in toggle is on

### Silence & manual controls
- [ ] **Silence pause:** stop speaking ~2s → catch-up scroll holds; resume speaking → it continues
- [ ] **Hover pause:** pointer over the prompter body pauses; leaving resumes
- [ ] **Click pause:** clicking holds even after the pointer leaves; clicking again resumes
- [ ] Hovering after a click-pause does not silently resume on mouse-out
- [ ] **Trackpad / wheel:** scrolling over the prompter nudges the offset
- [ ] **Shift + ↑/↓** nudges scroll during a session
- [ ] **⌘ + ↑/↓** adjusts speed during a session
- [ ] Manual mode scrolls continuously at the set speed
- [ ] Voice level meter animates with speech (when enabled)

### Microphone selection
- [ ] Settings → Microphone lists the built-in mic and any connected external/USB inputs
- [ ] "System default" follows the OS default input
- [ ] Selecting a specific device restarts capture cleanly and "Active input" reflects it
- [ ] Unplugging the selected device falls back without a crash

### Windowing & display
- [ ] Notch mode positions the prompter at top-center of the active display
- [ ] Floating mode: drag and resize; **position and size persist** across stop/start and relaunch
- [ ] Settings → Display lists each connected screen; selecting one moves the prompter there
- [ ] Disconnecting the chosen display falls back to the main display (prompter never stranded)
- [ ] Prompter is visible across Spaces and over fullscreen apps
- [ ] Start Prompter shows the countdown when Settings → Countdown > 0

### Presentation mode
- [ ] Enabling "Hide editor window while prompter runs" hides the editor on Start
- [ ] Stop (⌘.), speed (⌘↑/↓), and scroll (⇧↑/↓) still work while the editor is hidden
- [ ] Editor returns on Stop

### Mirror / hardware teleprompter
- [ ] Floating mode + "Mirror horizontally" renders text correctly through beam-splitter glass
- [ ] "Flip vertically" inverts top/bottom in floating mode
- [ ] Mirroring has no effect in notch mode

### Screen-share invisibility (privacy-critical)
- [ ] Settings → Privacy → **Run Screen-Share Privacy Test** opens the guided sheet
- [ ] Share the screen in **Zoom** → the prompter is NOT visible to the remote participant
- [ ] Share/record in **FaceTime** or QuickTime screen recording → the prompter does NOT appear
- [ ] Repeat after a macOS point-release update (capture behavior can change per OS version)

## Build verification (smoke)

```bash
swift build
swift build -c release
swift Scripts/verify-logic.swift
./Scripts/build-app.sh
open dist/NotchCue.app
```

## Related docs

- [features.md](features.md) — feature status matrix
- [tasks.md](tasks.md) — backlog & milestones
- [../README.md](../README.md) — overview, build, usage
