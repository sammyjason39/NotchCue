# NotchCue — Agent Guide

Guide for AI agents and developers working on NotchCue, a native macOS teleprompter inspired by [Moody](https://moody.mjarosz.com/).

---

## Product north star

**Say exactly what you meant to say** — script text lives next to the camera, invisible to the audience, advancing as the presenter speaks.

NotchCue is an open-source Moody-class teleprompter: notch-aligned overlay, speech-driven scroll, screen-share privacy, local scripts. Moody is the behavioral reference, not a code dependency.

---

## Repository layout

```
Sources/NotchCue/
  NotchCueApp.swift           App entry, menu commands
  AppState.swift              Central orchestrator (@MainActor)
  Models/
    AppSettings.swift         UserDefaults-backed preferences
    ScriptDocument.swift      Script model + welcome template
  Services/
    ScriptStore.swift         ~/Library/Application Support/NotchCue/Scripts/
    VoiceMonitor.swift        AVAudioEngine mic tap, level meter, calibration
    SpeechSyncService.swift   SFSpeechRecognizer streaming → aligner
    ScriptAligner.swift       Phrase split + fuzzy word matching
    ScrollEngine.swift        offset / targetOffset, manual + follow modes
    PrompterWindowManager.swift NSPanel (sharingType = .none)
    AudioLevelReader.swift    PCM RMS/peak helpers
  Views/
    ContentView.swift         NavigationSplitView shell
    ScriptEditorView.swift    Editor + Start/Stop + controls
    PrompterOverlayView.swift PhrasePrompterView (grey read / active / upcoming)
    VoiceInputPanel.swift     Mic level bar + speech sync status
    OnboardingView.swift      Voice calibration wizard
    SettingsView.swift        Appearance + scroll prefs
Resources/Info.plist          Mic + speech recognition usage strings
Scripts/build-app.sh          Release .app bundle → dist/NotchCue.app
docs/PRD.md                   Moody PRD reference
```

---

## Architecture (data flow)

```
Microphone
    │
    ▼
VoiceMonitor (AVAudioEngine tap)
    ├──► level / isSpeaking ──► VoiceInputPanel UI
    └──► onAudioBuffer ──► SpeechSyncService.appendAudioBuffer()
                                │
                                ▼
                         SFSpeechRecognizer (partial results)
                                │
                                ▼
                         ScriptAligner.align(transcript)
                                │
                    readThroughPhraseIndex, scrollCharacterIndex
                                │
                                ▼
AppState.updateScroll() @ 60 Hz
                                │
                    scrollEngine.targetOffset ← speechSync.targetScrollOffset()
                    scrollEngine.followTarget(snap on phrase complete)
                                │
                                ▼
PhrasePrompterView (offset y, phrase colors)
```

**Manual mode** bypasses speech: `ScrollEngine.advanceManual()` only.

---

## Conventions

| Rule | Detail |
|------|--------|
| Platform | macOS 14.7+, Swift 5.9+, SwiftUI + AppKit |
| Concurrency | Services that touch UI are `@MainActor` |
| State | Single `AppState` owns services; forward `objectWillChange` from child `ObservableObject`s |
| Persistence | `AppSettings` → UserDefaults; scripts → Application Support |
| Privacy panel | `PrompterPanel.sharingType = .none` — do not remove |
| Build | `swift build` then `./Scripts/build-app.sh` |
| Tests | XCTest requires full Xcode; `Scripts/verify-logic.swift` is a stub |

Do not add cloud sync, subscriptions, or cross-platform scope without explicit product decision.

---

## Critical known bugs (March 2026)

### P0 — Speech sync does not scroll or grey text (regression / incomplete)

**Symptom:** Mic level and transcript detection work; prompter text stays static — no scroll, no grey “already read” styling.

**Likely root causes to investigate:**

1. **Aligner never advances `currentWordIndex`** — transcript words may not match normalized script tokens (punctuation, homophones, on-device recognition quality). Verify `speechSync.transcript` updates in UI but `readThroughPhraseIndex` stays `-1`.
2. **`maxScrollOffset` is 0** — `contentHeight` from `PhrasePrompterView` preference may not propagate before first scroll ticks; fallback estimate may be wrong for short scripts.
3. **Scroll loop not driving UI** — `ScrollEngine.offset` changes must reach `PhrasePrompterView`; confirm Combine forwarding in `AppState.init`.
4. **Speech recognition not receiving buffers during prompter** — `recognitionRequest` is nil until `speechSync.start()` in `launchPrompter()`; confirm timing vs `VoiceMonitor.startMonitoring()`.
5. **On-device recognition only** — `requiresOnDeviceRecognition = true` when supported may fail silently on some locales; try cloud fallback or surface error.
6. **Layout map vs rendered text** — scroll offset uses character-index heuristics (`ScriptLayoutMap.charsPerLine`); actual SwiftUI line breaks may differ, making scroll imperceptible.

**Debug checklist:**

- Log in `ScriptAligner.align`: `spoken.count`, `bestScore`, `currentWordIndex`, `completedPhraseIndex`
- Log in `updateScroll`: `targetOffset`, `offset`, `maxScrollOffset`, `contentHeight`
- Confirm `settings.scrollMode == .voice` (not Manual)
- Confirm Speech Recognition permission in System Settings

### P1 — README claims features that are partial or removed

- “Pause when you pause” — volume-based pause was removed; speech-sync pause-on-silence not implemented
- “Hover pause” — removed from full overlay; only click pause on chrome remains
- Voice calibration affects mic meter, not speech sync matching

### P1 — Start prompter UX fragile

`PrompterSessionState` (`idle` → `requestingPermissions` → `countingDown` → `running`) gates all start entry points, including the menu command. Partial fixes: `isLaunching`/`canStartPrompter`, default countdown 0, prominent Start button.

### P2 — XCTest does not run under `swift test` without Xcode

`Tests/NotchCueTests/` needs Xcode toolchain or CI macOS runner.

### P2 — No automated speech-sync integration test

`Scripts/verify-logic.swift` gutted; aligner and scroll engine need unit tests with fixture transcripts.

---

## Moody-inspired gaps (agent context)

When fixing bugs or adding features, Moody’s public behavior is the bar:

| Moody behavior | NotchCue status |
|----------------|-----------------|
| Voice scroll follows speech, pauses when silent | **Broken** (align + scroll pipeline) |
| Grey / dim read portion | **Implemented in UI**, blocked by aligner |
| Hover to pause | Missing on text area |
| Trackpad scroll during presentation | Not implemented |
| Per-microphone selection in Settings | Not implemented (uses system default) |
| Voice calibration drives scroll | Calibration only affects level meter thresholds |
| Phrase/sentence snap scroll | Designed, not working end-to-end |

---

## Safe change zones

| Area | Risk | Notes |
|------|------|-------|
| `ScriptAligner.swift` | Medium | Core matching logic; add tests first |
| `SpeechSyncService.swift` | Medium | Recognition lifecycle, restart logic |
| `PrompterPanel.sharingType` | **High** | Breaking this exposes prompter on screen share |
| `AppSettings` keys | Medium | Migration for renamed keys |
| `PrompterWindowManager` | Low–Medium | Panel focus / multi-click issues |

---

## Agent workflow for speech-sync fix

1. Reproduce: build app, Speech Sync mode, short 3-sentence script, read aloud, watch `VoiceInputPanel` transcript line.
2. Instrument `ScriptAligner.align` — if `currentWordIndex` never increases, fix matching (consider [Needleman-Wunsch](https://en.wikipedia.org/wiki/Needleman%E2%80%93Wunsch_algorithm) or anchor on last matched word + suffix match).
3. If aligner advances but no scroll — fix `maxScrollOffset` / `contentHeight` / snap in `ScrollEngine.followTarget`.
4. If aligner advances but no grey — verify `readThroughPhraseIndex` reaches `PhrasePrompterView`.
5. Add unit tests in `Tests/NotchCueTests/ScriptAlignerTests.swift` with canned transcript sequences.
6. Update `docs/features.md` and `docs/tasks.md` when fixed.

---

## Permissions

| Permission | Info.plist key | Required for |
|------------|----------------|--------------|
| Microphone | `NSMicrophoneUsageDescription` | Level meter + speech buffers |
| Speech Recognition | `NSSpeechRecognitionUsageDescription` | Speech Sync mode |

Both must be granted for Speech Sync. Manual mode needs mic only if voice meter is shown.

---

## Commands

```bash
cd /Users/samueljason/Documents/GitHub/NotchCue
swift build
./Scripts/build-app.sh
open dist/NotchCue.app
```

---

## Related docs

- [features.md](features.md) — shipped vs planned capabilities
- [designs.md](designs.md) — UI/UX specification
- [tasks.md](tasks.md) — prioritized backlog
- [PRD.md](PRD.md) — Moody reference PRD
