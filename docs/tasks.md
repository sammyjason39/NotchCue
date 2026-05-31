# NotchCue — Tasks & Roadmap

Prioritized engineering backlog: bugs, Moody-inspired improvements, and milestones.

**Last updated:** 2026-05-31  
**Status:** Speech Sync is the critical path — voice is detected but scroll and read-state do not update.

---

## Priority legend

| Priority | Meaning |
|----------|---------|
| **P0** | Blocks core value proposition — fix before any feature work |
| **P1** | Major UX or parity gap with Moody |
| **P2** | Important but workaround exists |
| **P3** | Polish / nice-to-have |

---

## P0 — Critical bugs

### T-001 Fix Speech Sync end-to-end pipeline

**Problem:** User reports mic/voice detection works; prompter does not scroll; text does not turn grey.

**Acceptance criteria:**

- [ ] Read 3-sentence test script aloud → each sentence greys after completion
- [ ] View scrolls so active sentence sits in readable zone
- [ ] `VoiceInputPanel` shows phrase number advancing
- [ ] Works with on-device recognition (Apple Silicon, en-US)

**Tasks:**

- [ ] Add debug overlay (dev-only): show `currentWordIndex`, `readThroughPhraseIndex`, `offset`, `maxScrollOffset`
- [ ] Reproduce with instrumented `ScriptAligner.align` — log `bestScore`, `bestEnd`
- [ ] Fix word matching: test homophones, numbers, contractions, punctuation boundaries
- [ ] Consider **incremental alignment**: anchor at last confirmed word, match transcript **suffix** only
- [ ] Validate `contentHeight` > 0 within 500ms of prompter show; fix preference propagation if not
- [ ] Ensure `updateScroll` runs: timer on `.common` mode, `isPrompterActive == true`
- [ ] Fallback: if aligner score low but transcript non-empty, advance on **sentence boundary detection** in transcript
- [ ] Add `ScriptAlignerTests` with fixtures (see T-010)

**Files:** `ScriptAligner.swift`, `SpeechSyncService.swift`, `AppState.swift`, `PrompterOverlayView.swift`, `ScrollEngine.swift`

---

### T-002 Verify speech buffers reach recognizer during session

**Problem:** Recognition may start after buffers already flowing, or restart may drop audio.

**Acceptance criteria:**

- [ ] `recognitionRequest` non-nil before first buffer append after Start
- [ ] Transcript updates within 2s of speaking with prompter active

**Tasks:**

- [ ] Audit order in `launchPrompter`: `loadScript` → `speechSync.start()` → `windowManager.show` → `startScrollLoop`
- [ ] Queue buffers if `recognitionRequest` nil (ring buffer, max 1s)
- [ ] Surface `speechSync.errorMessage` in prompter overlay when recognition fails

**Files:** `SpeechSyncService.swift`, `VoiceMonitor.swift`, `AppState.swift`

---

### T-003 Fix scroll offset vs rendered layout mismatch

**Problem:** `ScriptLayoutMap` estimates lines from character count; SwiftUI wraps differently → scroll appears stuck.

**Acceptance criteria:**

- [ ] Scroll position matches visual phrase boundaries within one line height

**Tasks:**

- [ ] Measure actual phrase positions via `GeometryReader` per phrase (preference keys)
- [ ] Replace `charsPerLine` heuristic with measured Y offsets
- [ ] Store `[phraseID: CGFloat]` offset map in `AppState`

**Files:** `PrompterOverlayView.swift`, `ScriptLayoutMap.swift`, `AppState.swift`

---

## P1 — Major UX & Moody parity

### T-004 Single-click Start Prompter

**Problem:** Users needed many clicks to start; async permissions unclear.

**Acceptance criteria:**

- [ ] One click starts prompter when permissions granted
- [ ] Clear inline error if permission denied
- [ ] Button shows Starting… and is disabled during launch

**Tasks:**

- [x] `isLaunching` guard (partial)
- [x] Prominent Start button in editor (partial)
- [x] Default countdown 0 (partial)
- [ ] Pre-request speech permission on first app launch with explainer sheet
- [ ] Do not block Start on voice **calibration** (only permissions)
- [ ] Remove duplicate/conflicting start paths that steal focus

**Files:** `ScriptEditorView.swift`, `ContentView.swift`, `AppState.swift`

---

### T-005 Pause when user stops speaking (Moody)

**Problem:** Scroll continues in manual mode only; Speech Sync should hold when silent.

**Acceptance criteria:**

- [ ] No phrase advance while silent > 1.5s
- [ ] Resume when speech continues

**Tasks:**

- [ ] Track last transcript change timestamp in `SpeechSyncService`
- [ ] Set `scrollEngine.isPaused` when stale (configurable hang time)
- [ ] Distinguish “paused” from user click-pause in UI

**Files:** `SpeechSyncService.swift`, `ScrollEngine.swift`, `PrompterOverlayView.swift`

---

### T-006 Hover pause on prompter body (Moody)

**Acceptance criteria:**

- [ ] Mouse over text area pauses scroll; leaving resumes (unless click-paused)

**Files:** `PrompterOverlayView.swift`, `ScrollEngine.swift`

---

### T-007 Microphone device selection (Moody Settings)

**Acceptance criteria:**

- [ ] Settings lists input devices; selection persists
- [ ] Changing device restarts `VoiceMonitor` graph

**Tasks:**

- [ ] Enumerate `AVCaptureDevice` / audio devices
- [ ] Set `AVAudioEngine.inputNode` device if API allows, or document system default limitation

**Files:** `VoiceMonitor.swift`, `SettingsView.swift`, `AppSettings.swift`

---

### T-008 Voice calibration copy + behavior honesty

**Problem:** Users think calibration enables speech sync; it only tunes meter threshold.

**Tasks:**

- [ ] Update onboarding copy: “Improves voice meter; Speech Sync uses Apple speech recognition”
- [ ] Optional: use calibration SNR to set aligner confidence threshold
- [ ] README + features.md sync

**Files:** `OnboardingView.swift`, `VoiceInputPanel.swift`, `README.md`

---

### T-009 Trackpad scroll during presentation (Moody)

**Acceptance criteria:**

- [ ] Scroll wheel over prompter nudges offset
- [ ] Does not scroll main window when prompter key

**Files:** `PrompterPanel`, `PrompterOverlayView.swift`, `AppState.swift`

---

## P2 — Quality & maintainability

### T-010 Unit test suite for ScriptAligner

**Fixtures:**

```text
Script: "Hello world. This is a test. Goodbye."
Transcript sequence: "hello" → "hello world" → "hello world this is" → …
Expected: currentWordIndex and completedPhraseIndex after each step
```

**Files:** `Tests/NotchCueTests/ScriptAlignerTests.swift`

---

### T-011 CI on macOS GitHub Actions

- [ ] `swift build`, `./Scripts/build-app.sh`
- [ ] Run aligner tests
- [ ] Artifact `NotchCue.app`

---

### T-012 Update TESTING.md and README

- [ ] Mark Speech Sync as manual QA with pass/fail criteria
- [ ] Remove false claims: hover pause, pause-when-silent until shipped
- [ ] Link to docs/features.md, docs/tasks.md

---

### T-013 Speech recognition fallback

**Problem:** `requiresOnDeviceRecognition = true` may fail on some locales/devices.

**Tasks:**

- [ ] Try on-device first; fall back to network recognition with user consent
- [ ] Settings toggle: “On-device recognition only”

**Files:** `SpeechSyncService.swift`, `SettingsView.swift`

---

### T-014 Prompter countdown ordering

**Problem:** Countdown overlay on main window while prompter may already show.

**Tasks:**

- [ ] Option A: show countdown on prompter panel
- [ ] Option B: delay `windowManager.show` until after countdown

**Files:** `AppState.swift`, `PrompterOverlayView.swift`

---

## P3 — Future features (Moody-inspired)

### T-020 Mirror / flip text for physical teleprompter

For Elgato / mirror glass setups. Horizontal flip toggle in Settings when floating mode.

---

### T-021 Import / export scripts

.txt / .md import; export current script. Drag-drop onto app icon.

---

### T-022 Presentation mode

Hide main editor window when prompter runs; menu bar extra for Stop + speed.

---

### T-023 Phrase progress indicator

“Line 4 of 28” or thin progress bar — reduces anxiety on long scripts.

---

### T-024 Multi-display picker

Choose which screen gets notch/floating placement on launch.

---

### T-025 Custom fonts & line spacing

Beyond system rounded; dyslexia-friendly options.

---

### T-026 Screen-share privacy self-test

Guided test: “Start fake share” instructions + link to Apple docs.

---

### T-027 Remote control via iPhone

🚫 Not Moody scope — defer unless product expands.

---

## Milestones

### M1 — “It scrolls” (current sprint)

| Task | Owner | Done |
|------|-------|------|
| T-001 | — | ☐ |
| T-002 | — | ☐ |
| T-003 | — | ☐ |
| T-010 | — | ☐ |

**Exit:** Demo video of 30s script with grey + scroll working.

---

### M2 — Moody core parity

| Task | Done |
|------|------|
| T-004 | ☐ |
| T-005 | ☐ |
| T-006 | ☐ |
| T-007 | ☐ |
| T-009 | ☐ |

**Exit:** Side-by-side checklist with Moody FAQ behaviors.

---

### M3 — Polish & ship

| Task | Done |
|------|------|
| T-011 | ☐ |
| T-012 | ☐ |
| T-020 | ☐ |
| T-021 | ☐ |
| T-022 | ☐ |

**Exit:** Public release candidate; updated README; TestFlight or direct .app download.

---

## Bug register (living)

| ID | Summary | Reported | Status |
|----|---------|----------|--------|
| BUG-001 | Speech detected, no scroll/grey | 2026-05-31 | Open — P0 |
| BUG-002 | Multiple clicks to start prompter | 2026-05-31 | Partial fix |
| BUG-003 | README overstates voice pause / hover | 2026-05-31 | Open — T-012 |
| BUG-004 | Calibration misleading for speech sync | 2026-05-31 | Open — T-008 |
| BUG-005 | `swift test` fails without Xcode | Known | T-011 |

---

## Suggested investigation order (next agent session)

1. **T-001** — Add temporary debug HUD to prompter showing aligner state live.
2. Run with 1-sentence script; speak slowly; confirm whether `currentWordIndex` moves.
3. If index moves but no scroll → **T-003** measured layout.
4. If index stuck → rewrite suffix matcher in **ScriptAligner** + **T-010** tests.
5. If no transcript during prompter → **T-002** buffer pipeline.

---

## Related docs

- [agents.md](agents.md) — architecture & agent workflow
- [features.md](features.md) — feature status matrix
- [designs.md](designs.md) — UI spec
- [PRD.md](PRD.md) — Moody reference
