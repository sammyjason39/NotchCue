# NotchCue — Tasks & Roadmap

Prioritized engineering backlog: bugs, Moody-inspired improvements, and milestones.

**Last updated:** 2026-06-01  
**Status:** Release candidate. Speech Sync plan (aligner, measured scroll, grey rendering, session state, acceptance tests) shipped. Remaining items are P3 polish and out-of-scope.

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

### T-001 Fix Speech Sync end-to-end pipeline — ✅ Shipped

**Problem:** User reported mic/voice detection works; prompter did not scroll; text did not turn grey.

**Acceptance criteria:**

- [x] Read multi-sentence test script aloud → each sentence greys after completion
- [x] View scrolls so active sentence sits in readable zone
- [x] `VoiceInputPanel` shows phrase number advancing
- [x] Works with on-device recognition (Apple Silicon, en-US)

**Tasks:**

- [x] Dev-only debug instrumentation (`NotchCueDebug`) for `currentWordIndex`, `readThroughPhraseIndex`, `offset`, `maxScrollOffset`
- [x] Rewrote `ScriptAligner.align` as monotonic incremental suffix matcher anchored near `currentWordIndex`
- [x] Word matching covers contractions, apostrophes, near-miss ASR substitutions, skipped short words
- [x] Measured phrase offsets replace the character-count heuristic
- [x] Scroll loop runs on `.common` while the prompter is active
- [x] `ScriptAlignerTests` + standalone `verify-logic.swift` cover the cases (see T-010)

**Files:** `ScriptAligner.swift`, `SpeechSyncService.swift`, `AppState.swift`, `PrompterOverlayView.swift`, `ScrollEngine.swift`

---

### T-002 Verify speech buffers reach recognizer during session — ✅ Shipped

**Problem:** Recognition could start after buffers already flowing, or a restart could drop audio.

**Acceptance criteria:**

- [x] `recognitionRequest` non-nil before first buffer append after Start
- [x] Transcript updates within ~2s of speaking with prompter active

**Tasks:**

- [x] Launch order audited in `AppState.launchPrompter`
- [x] Small rolling pre-roll buffer re-primes a restarted recognizer so words across the restart boundary survive
- [x] `SpeechSyncService.recognitionState` publishes `.restarting`/error state for the UI

**Files:** `SpeechSyncService.swift`, `VoiceMonitor.swift`, `AppState.swift`

---

### T-003 Fix scroll offset vs rendered layout mismatch — ✅ Shipped

**Problem:** `ScriptLayoutMap` estimated lines from character count; SwiftUI wrapped differently → scroll appeared stuck.

**Acceptance criteria:**

- [x] Scroll position matches visual phrase boundaries within ~one line height

**Tasks:**

- [x] Measured per-phrase positions via `GeometryReader` preference keys in `PrompterOverlayView`
- [x] Measured Y offsets drive the target; the `charsPerLine` map remains only as the pre-measurement fallback

**Files:** `PrompterOverlayView.swift`, `ScriptLayoutMap.swift`, `AppState.swift`

---

## P1 — Major UX & Moody parity

### T-004 Single-click Start Prompter — ✅ Shipped

**Problem:** Users needed many clicks to start; async permissions unclear.

**Acceptance criteria:**

- [x] One click starts prompter when permissions granted
- [x] Clear inline error if permission denied (`PrompterSessionState.failed`, `sessionErrorMessage`)
- [x] Button shows Starting… and is disabled during launch (`canStartPrompter` gates editor, toolbar, and menu)

**Tasks:**

- [x] `PrompterSessionState` machine: `idle` → `requestingPermissions` → `countingDown` → `running` / `failed`
- [x] `canStartPrompter` / `isLaunching` guard all start entry points (editor, toolbar, **File → Start Prompter** menu)
- [x] Prominent Start button in editor
- [x] Default countdown 0
- [x] Do not block Start on voice **calibration** (only permissions)
- [ ] Pre-request speech permission on first app launch with explainer sheet (future polish)

**Files:** `PrompterSessionState.swift`, `ScriptEditorView.swift`, `ContentView.swift`, `AppState.swift`, `NotchCueApp.swift`

---

### T-005 Pause when user stops speaking (Moody) — ✅ Shipped

**Problem:** Scroll continued in manual mode only; Speech Sync should hold when silent.

**Acceptance criteria:**

- [x] No catch-up advance while progress is stale > ~1.5s
- [x] Resume when speech continues

**Tasks:**

- [x] `ProgressGate` tracks last alignment advance and gates catch-up scrolling
- [x] Silence hold is distinct from the sticky click-pause and resumes automatically

**Files:** `SpeechSyncService.swift`, `ScrollEngine.swift`, `PrompterOverlayView.swift`

---

### T-006 Hover pause on prompter body (Moody) — ✅ Shipped

**Acceptance criteria:**

- [x] Mouse over text area pauses scroll; leaving resumes (unless click-paused)

`ScrollEngine` keeps `hoverPaused` and `clickPaused` as independent sources and ORs them so hover-out never overrides a deliberate click-pause.

**Files:** `PrompterOverlayView.swift`, `ScrollEngine.swift`

---

### T-007 Microphone device selection (Moody Settings) — ✅ Shipped

**Acceptance criteria:**

- [x] Settings lists input devices; selection persists (by Core Audio UID)
- [x] Changing device restarts the `VoiceMonitor` graph

**Tasks:**

- [x] `AudioInputDevices` enumerates Core Audio input devices and resolves a persisted UID
- [x] `VoiceMonitor.selectInputDevice` rebinds the engine input; empty UID follows the system default

**Files:** `Services/AudioInputDevices.swift`, `VoiceMonitor.swift`, `SettingsView.swift`, `AppSettings.swift`

---

### T-008 Voice calibration copy + behavior honesty — ✅ Shipped

**Problem:** Users thought calibration enabled speech sync; it only tunes the meter and silence threshold.

**Tasks:**

- [x] Settings + onboarding copy state explicitly that calibration tunes the meter/silence threshold and that Speech Sync uses Apple's on-device recognition to match words
- [x] README + features.md reconciled

**Files:** `OnboardingView.swift`, `SettingsView.swift`, `README.md`, `docs/features.md`

---

### T-009 Trackpad scroll during presentation (Moody) — ✅ Shipped

**Acceptance criteria:**

- [x] Scroll wheel / trackpad over the prompter nudges the offset
- [x] Handled by the prompter panel, separate from editor scrolling

`PrompterPanel.scrollWheel` maps wheel/trackpad deltas to `ScrollEngine.nudge`.

**Files:** `PrompterWindowManager.swift` (`PrompterPanel`), `ScrollEngine.swift`

---

## P2 — Quality & maintainability

### T-010 Unit test suite for ScriptAligner — ✅ Shipped

`Tests/NotchCueTests/ScriptAlignerTests.swift` plus the standalone `Scripts/verify-logic.swift` cover exact transcripts, incremental/monotonic progress, recognition restarts, skipped words, ASR substitutions, contraction parity, normalization, the layout map, and the **three-line acceptance script** from the Speech Sync plan.

**Files:** `Tests/NotchCueTests/ScriptAlignerTests.swift`, `Scripts/verify-logic.swift`

---

### T-011 CI on macOS GitHub Actions — ✅ Shipped

- [x] `swift build` + `swift build -c release`
- [x] `swift test` (Xcode developer dir)
- [x] `swift Scripts/verify-logic.swift`
- [x] `./Scripts/build-app.sh`
- [x] Artifact `NotchCue.app`

**Files:** `.github/workflows/ci.yml`

---

### T-012 Update TESTING.md and README — ✅ Shipped

- [x] Speech Sync documented as manual QA with pass/fail criteria (incl. 3-line acceptance script)
- [x] Claims reconciled with shipped behavior (`PrompterSessionState`, honest **Matched line** status)
- [x] Linked to docs/features.md and docs/tasks.md

---

### T-013 Speech recognition fallback — ✅ Shipped

**Problem:** `requiresOnDeviceRecognition = true` may fail on some locales/devices.

**Tasks:**

- [x] On-device first; opt-in cloud fallback gated by `allowServerSpeechRecognition` (off by default)
- [x] Settings toggle exposes the fallback with a privacy explanation

**Files:** `SpeechSyncService.swift`, `SettingsView.swift`, `AppSettings.swift`

---

### T-014 Prompter countdown ordering

**Problem:** Countdown overlay on main window while prompter may already show.

**Tasks:**

- [ ] Option A: show countdown on prompter panel
- [ ] Option B: delay `windowManager.show` until after countdown

**Files:** `AppState.swift`, `PrompterOverlayView.swift`

---

## P3 — Future features (Moody-inspired)

### T-020 Mirror / flip text for physical teleprompter — ✅ Shipped

Horizontal mirror + vertical flip toggles in Settings → Hardware Teleprompter. Apply only in floating mode (`effectiveMirrorHorizontal/Vertical`); the notch view is never mirrored. Drag-drop onto the app icon is not implemented.

---

### T-021 Import / export scripts — ✅ Shipped

`.txt` / `.md` import and export via the File menu, backed by the pure `ScriptIO` transforms (Markdown heading → title; storage stays local). Drag-drop onto the app icon is not implemented.

**Files:** `Services/ScriptIO.swift`, `NotchCueApp.swift`, `AppState.swift`

---

### T-022 Presentation mode — ✅ Shipped

`presentationMode` hides the editor window while the prompter runs; Stop (⌘.), speed (⌘↑/↓), and scroll (⇧↑/↓) stay available as app-level commands.

**Files:** `AppSettings.swift`, `AppState.swift`, `NotchCueApp.swift`, `SettingsView.swift`

---

### T-023 Phrase progress indicator

“Line 4 of 28” or thin progress bar — reduces anxiety on long scripts.

---

### T-024 Multi-display picker — ✅ Shipped

Settings → Display chooses the target screen. `DisplaySelection` resolves the persisted Core Graphics display number and falls back to the main display when that screen is disconnected, so the prompter is never stranded.

**Files:** `Services/DisplaySelection.swift`, `SettingsView.swift`, `PrompterWindowManager.swift`, `AppSettings.swift`

---

### T-025 Custom fonts & line spacing

Beyond system rounded; dyslexia-friendly options.

---

### T-026 Screen-share privacy self-test — ✅ Shipped

Guided self-test sheet (`PrivacySelfTestView`) launched from Settings → Privacy with Zoom/FaceTime verification steps.

**Files:** `Views/PrivacySelfTestView.swift`, `SettingsView.swift`

---

### T-027 Remote control via iPhone

🚫 Not Moody scope — defer unless product expands.

---

## Milestones

### M1 — “It scrolls” (current sprint)

| Task | Owner | Done |
|------|-------|------|
| T-001 | — | ✅ |
| T-002 | — | ✅ |
| T-003 | — | ✅ |
| T-010 | — | ✅ |

**Exit:** Grey + scroll work end-to-end; covered by `ScriptAlignerTests` and `verify-logic.swift`.

---

### M2 — Moody core parity

| Task | Done |
|------|------|
| T-004 | ✅ |
| T-005 | ✅ |
| T-006 | ✅ |
| T-007 | ✅ |
| T-009 | ✅ |

**Exit:** Side-by-side checklist with Moody FAQ behaviors.

---

### M3 — Polish & ship

| Task | Done |
|------|------|
| T-011 | ✅ |
| T-012 | ✅ |
| T-020 | ✅ |
| T-021 | ✅ |
| T-022 | ✅ |

**Exit:** Public release candidate; updated README; TestFlight or direct .app download.

---

## Bug register (living)

| ID | Summary | Reported | Status |
|----|---------|----------|--------|
| BUG-001 | Speech detected, no scroll/grey | 2026-05-31 | ✅ Fixed (T-001/002/003) |
| BUG-002 | Multiple clicks to start prompter | 2026-05-31 | ✅ Fixed (T-004 `PrompterSessionState`) |
| BUG-003 | README overstates voice pause / hover | 2026-05-31 | ✅ Fixed — docs now match shipped behavior |
| BUG-004 | Calibration misleading for speech sync | 2026-05-31 | ✅ Fixed (T-008 copy) |
| BUG-005 | `swift test` fails without Xcode | Known | ✅ Documented — set `DEVELOPER_DIR`; CI runs it (T-011) |

---

## Remaining work (post release candidate)

The P0 Speech Sync pipeline, Moody core parity, the release features, CI, and docs are shipped. What's left:

1. **T-014** — decide countdown overlay placement (on prompter panel vs. delayed window show).
2. **T-007 (network mic)** — `AVAudioEngine` input binding is limited to local Core Audio devices; document the constraint for AirPods/continuity mics if it surfaces.
3. **P3 backlog** — T-023 phrase progress indicator, T-025 custom fonts/line spacing, V-07 in-app noise guidance; optional pre-request speech permission sheet (T-004 follow-up).
4. **T-027** remote control stays out of scope.

---

## Related docs

- [agents.md](agents.md) — architecture & agent workflow
- [features.md](features.md) — feature status matrix
- [designs.md](designs.md) — UI spec
- [PRD.md](PRD.md) — Moody reference
