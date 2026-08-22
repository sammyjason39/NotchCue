# NotchCue — Feature Catalog

Complete inventory of NotchCue capabilities: shipped, partial, broken, and planned. Moody ([moody.mjarosz.com](https://moody.mjarosz.com/)) is the inspiration benchmark.

**Legend:** ✅ Shipped · ⚠️ Partial · ❌ Broken · 🔲 Planned · 🚫 Out of scope

---

## 1. Display & placement

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| D-01 | Notch-aligned prompter | ✅ | Top-center; uses `NSScreen.safeAreaInsets` + menu bar height |
| D-02 | Floating window mode | ✅ | Draggable, resizable; move/resize persists via `PrompterWindowManager` |
| D-03 | Always on top | ✅ | `NSPanel` level `.floating` |
| D-04 | All Spaces + fullscreen auxiliary | ✅ | `collectionBehavior` |
| D-05 | Screen-share invisibility | ✅ | `sharingType = .none` on prompter panel |
| D-06 | Multi-display pick | ✅ | Settings → Display picker; `DisplaySelection` falls back to main if unplugged |
| D-07 | Mirror / flip for hardware prompter | ✅ | Horizontal + vertical; floating mode only (`effectiveMirror*`) |
| D-08 | Per-monitor notch detection | 🔲 | Non-notch Macs rely on floating mode |

---

## 2. Scrolling & playback

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| S-01 | Manual continuous scroll | ✅ | Fixed px/s × speed setting |
| S-02 | Speech Sync (voice-driven) | ✅ | Monotonic `ScriptAligner`; measured phrase offsets; grey + snap scroll on line completion |
| S-03 | Pause when user stops speaking | ✅ | `ProgressGate` holds catch-up after ~1.5s of stale progress; resumes on speech |
| S-04 | Grey / dim already-read text | ✅ | Driven by `readThroughPhraseIndex` |
| S-05 | Word-level grey within active sentence | ✅ | Driven by `currentWordIndex` |
| S-06 | Snap scroll to next sentence | ✅ | `ScrollEngine.followTarget(snap:)` keyed to measured phrase offsets |
| S-07 | Hover to pause | ✅ | Hover pause is OR-combined with click-pause so neither clobbers the other |
| S-08 | Click pause/resume | ✅ | Chrome button on prompter |
| S-09 | Trackpad / mouse wheel scroll | ✅ | `PrompterPanel.scrollWheel` nudges offset over the prompter body |
| S-10 | Keyboard nudge (Shift+↑/↓) | ✅ | Local key monitor during session |
| S-11 | Speed adjust (⌘↑/↓) | ✅ | 0.2–3.0× |
| S-12 | Default speed in Settings | ✅ | Persists |
| S-13 | Countdown before start | ✅ | 0–10s; default now 0 |
| S-14 | Progress within script | 🔲 | Moody: implicit via scroll; future phrase counter UI |

---

## 3. Speech & voice

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| V-01 | Microphone level meter | ✅ | RMS + auto-gain for quiet mics |
| V-02 | Speech recognition (Apple) | ✅ | On-device first; opt-in cloud fallback; UI shows **Matched line N** only when words align |
| V-03 | Script word alignment | ✅ | Monotonic suffix matcher with normalization; covered by `verify-logic.swift` |
| V-04 | Voice calibration wizard | ✅ | Silence + speech capture; tunes meter + silence threshold (copy is explicit it is not recognition) |
| V-05 | Mic sensitivity slider | ✅ | Affects calibrated threshold |
| V-06 | Microphone device picker | ✅ | `AudioInputDevices` enumeration; UID persisted in `selectedInputDeviceUID` |
| V-07 | Background noise guidance | 🔲 | Moody FAQ: headphones recommended; in-app tip needed |
| V-08 | Recognition auto-restart | ✅ | Rolling pre-roll buffer re-primes a restarted recognizer without losing words |
| V-09 | Locale / language selection | 🔲 | Uses `Locale.current` only |

---

## 4. Content & scripts

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| C-01 | Built-in script editor | ✅ | Title + body, ⌘S save |
| C-02 | Local script library | ✅ | UUID JSON files in Application Support |
| C-03 | Create / delete scripts | ✅ | List + toolbar |
| C-04 | Welcome script on first run | ✅ | `ScriptDocument.welcome` |
| C-05 | Import / export (.txt, .md) | ✅ | `ScriptIO` pure transforms; File menu Import/Export; stays local-only |
| C-06 | Rich text / bold cues | 🔲 | Plain text only |
| C-07 | Script sections / markers | 🔲 | For long webinars |
| C-08 | Cloud sync | 🚫 | Local-only by design (Moody parity) |

---

## 5. Customization

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| U-01 | Text size | ✅ | 12–36 pt |
| U-02 | Text color presets | ✅ | 5 hex swatches |
| U-03 | Window width / height | ✅ | Sliders in Settings |
| U-04 | Show/hide voice meter on prompter | ✅ | Toggle |
| U-05 | Custom fonts | 🔲 | System rounded only |
| U-06 | Line spacing control | 🔲 | Fixed in layout map |
| U-07 | Opacity / background blur | 🔲 | Fixed 78% black |

---

## 6. System integration

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| I-01 | Menu commands (Prompter menu) | ✅ | Start/stop, speed, nudge |
| I-02 | Keyboard shortcuts | ✅ | ⇧⌘R, ⌘., ⇧↑/↓, ⌘↑/↓ |
| I-03 | Settings window | ✅ | Standard SwiftUI Settings scene |
| I-04 | Mic permission prompt | ✅ | |
| I-05 | Speech recognition permission | ✅ | Required for Speech Sync |
| I-06 | Intel + Apple Silicon | ✅ | Universal binary via Swift PM |
| I-07 | macOS 14.7+ | ✅ | Per PRD alignment |
| I-08 | Windows / Linux | 🚫 | Moody: macOS only |
| I-09 | Presentation mode (hide editor) | ✅ | `presentationMode`; menu commands stay live |

---

## 7. Privacy & trust

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| P-01 | Local script storage | ✅ | No network calls for content; import/export keep files local |
| P-02 | Prompter hidden from capture | ✅ | Verify per OS version in QA |
| P-03 | No analytics / telemetry | ✅ | None implemented |
| P-04 | Privacy copy in Settings | ✅ | Short explanation |
| P-05 | Screen-share privacy self-test | ✅ | `PrivacySelfTestView` guided Zoom/FaceTime check |
| P-06 | On-device speech by default | ✅ | Cloud fallback is opt-in (`allowServerSpeechRecognition`) |

---

## 8. Quality & developer experience

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| Q-01 | Swift PM build | ✅ | `swift build` / `swift build -c release` |
| Q-02 | .app bundle script | ✅ | `Scripts/build-app.sh` (ad-hoc signs with entitlements) |
| Q-03 | Unit tests (ScrollEngine, settings) | ✅ | `ScrollBehaviorTests`, `NotchCueTests`; `swift test` needs Xcode |
| Q-04 | ScriptAligner unit tests | ✅ | `ScriptAlignerTests` + `verify-logic.swift` incl. 3-line acceptance fixture |
| Q-05 | Manual QA checklist | ✅ | `docs/TESTING.md` covers Speech Sync + release features |
| Q-06 | CI (GitHub Actions macOS) | ✅ | `.github/workflows/ci.yml` builds, tests, verifies, packages |
| Q-07 | Import/export + audio device tests | ✅ | `ScriptIOTests`, `AudioInputDeviceTests`, `ReleaseFeatureTests` |

---

## Moody parity matrix

| Moody capability | NotchCue |
|------------------|----------|
| Notch placement | ✅ |
| Floating window | ✅ |
| Voice-activated scroll | ✅ |
| Pause when silent | ✅ |
| Manual + keyboard control | ✅ |
| Hover pause | ✅ |
| Trackpad scroll | ✅ |
| Countdown | ✅ |
| Voice visual feedback | ✅ |
| Text size / color | ✅ |
| Window sizing | ✅ (Moody: more sizing planned publicly) |
| Built-in editor | ✅ |
| Import / export scripts | ✅ |
| Local scripts | ✅ |
| Screen-share invisible | ✅ |
| Mirror / flip (hardware rigs) | ✅ |
| Voice calibration | ✅ (meter + silence; recognition matches words) |
| Mic selection | ✅ |
| Multi-display picker | ✅ |
| One-time purchase | N/A (open source) |
| Under 1 min setup | ⚠️ (permissions friction) |

---

## Target user stories (from Moody PRD)

1. **Founder pitching investors** — notch script, eye contact, invisible in Zoom share → S-02 + D-05 ✅; verify with P-05 self-test.
2. **Coach live webinar** — voice-paced scroll, natural pauses → S-02 + S-03 ✅.
3. **Remote worker standup** — quick script, one-click start → S-01 + I-02 + S-02 ✅.
4. **Creator with Elgato prompter** — floating resizable window with mirrored glass → D-02 + D-07 ✅.
5. **Privacy-conscious user** — local-only scripts, on-device speech → P-01 + P-06 ✅.

---

## Success metrics (suggested)

| Metric | Target |
|--------|--------|
| Time to first prompter session | < 60 s after permissions |
| Speech Sync phrase advance rate | > 95% on 10-sentence test script (see `docs/TESTING.md` acceptance script) |
| Screen-share leakage reports | 0 |
| Single-click start success | 100% without repeated clicks |

---

## Related docs

- [tasks.md](tasks.md) — implementation backlog
- [designs.md](designs.md) — UI specification
- [agents.md](agents.md) — architecture for contributors
- [PRD.md](PRD.md) — Moody reference PRD
