# NotchCue — Feature Catalog

Complete inventory of NotchCue capabilities: shipped, partial, broken, and planned. Moody ([moody.mjarosz.com](https://moody.mjarosz.com/)) is the inspiration benchmark.

**Legend:** ✅ Shipped · ⚠️ Partial · ❌ Broken · 🔲 Planned · 🚫 Out of scope

---

## 1. Display & placement

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| D-01 | Notch-aligned prompter | ✅ | Top-center; uses `NSScreen.safeAreaInsets` + menu bar height |
| D-02 | Floating window mode | ✅ | Draggable, resizable; position persisted |
| D-03 | Always on top | ✅ | `NSPanel` level `.floating` |
| D-04 | All Spaces + fullscreen auxiliary | ✅ | `collectionBehavior` |
| D-05 | Screen-share invisibility | ✅ | `sharingType = .none` on prompter panel |
| D-06 | Multi-display pick | 🔲 | Moody: launches on active screen; no picker yet |
| D-07 | Mirror / flip for hardware prompter | 🔲 | Moody floating mode supports Elgato-style setups |
| D-08 | Per-monitor notch detection | 🔲 | Non-notch Macs rely on floating mode |

---

## 2. Scrolling & playback

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| S-01 | Manual continuous scroll | ✅ | Fixed px/s × speed setting |
| S-02 | Speech Sync (voice-driven) | ❌ | **P0 bug:** detection works; scroll + grey state do not update in practice |
| S-03 | Pause when user stops speaking | 🔲 | Moody core behavior; was volume-based, removed; needs speech pipeline hook |
| S-04 | Grey / dim already-read text | ⚠️ | UI implemented (`PhrasePrompterView`); blocked by aligner not advancing |
| S-05 | Word-level grey within active sentence | ⚠️ | UI implemented; same blocker |
| S-06 | Snap scroll to next sentence | ⚠️ | Logic in `ScrollEngine.followTarget(snap:)` + aligner; not reaching user |
| S-07 | Hover to pause | 🔲 | Removed from overlay; Moody has hover on prompter body |
| S-08 | Click pause/resume | ✅ | Chrome button on prompter |
| S-09 | Trackpad / mouse wheel scroll | 🔲 | Moody supports trackpad during presentation |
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
| V-02 | Speech recognition (Apple) | ⚠️ | Streams transcript; on-device when available |
| V-03 | Script word alignment | ❌ | `ScriptAligner` fuzzy match — insufficient in real use |
| V-04 | Voice calibration wizard | ⚠️ | Silence + speech capture; tunes **meter threshold only** |
| V-05 | Mic sensitivity slider | ✅ | Affects calibrated threshold |
| V-06 | Microphone device picker | 🔲 | Moody: select mic in Settings |
| V-07 | Background noise guidance | 🔲 | Moody FAQ: headphones recommended; in-app tip needed |
| V-08 | Recognition auto-restart | ⚠️ | Implemented on task end; needs field validation |
| V-09 | Locale / language selection | 🔲 | Uses `Locale.current` only |

---

## 4. Content & scripts

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| C-01 | Built-in script editor | ✅ | Title + body, ⌘S save |
| C-02 | Local script library | ✅ | UUID JSON files in Application Support |
| C-03 | Create / delete scripts | ✅ | List + toolbar |
| C-04 | Welcome script on first run | ✅ | `ScriptDocument.welcome` |
| C-05 | Import / export (.txt, .md) | 🔲 | Moody: paste-focused; useful for NotchCue |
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

---

## 7. Privacy & trust

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| P-01 | Local script storage | ✅ | No network calls for content |
| P-02 | Prompter hidden from capture | ✅ | Verify per OS version in QA |
| P-03 | No analytics / telemetry | ✅ | None implemented |
| P-04 | Privacy copy in Settings | ✅ | Short explanation |

---

## 8. Quality & developer experience

| ID | Feature | Status | Notes |
|----|---------|--------|-------|
| Q-01 | Swift PM build | ✅ | `swift build` |
| Q-02 | .app bundle script | ✅ | `Scripts/build-app.sh` |
| Q-03 | Unit tests (ScrollEngine, settings) | ⚠️ | Exist; `swift test` needs Xcode |
| Q-04 | ScriptAligner unit tests | 🔲 | Critical for speech sync |
| Q-05 | Manual QA checklist | ✅ | `docs/TESTING.md` (needs update for Speech Sync) |
| Q-06 | CI (GitHub Actions macOS) | 🔲 | |

---

## Moody parity matrix

| Moody capability | NotchCue |
|------------------|----------|
| Notch placement | ✅ |
| Floating window | ✅ |
| Voice-activated scroll | ❌ |
| Pause when silent | 🔲 |
| Manual + keyboard control | ✅ |
| Hover pause | 🔲 |
| Countdown | ✅ |
| Voice visual feedback | ✅ |
| Text size / color | ✅ |
| Window sizing | ✅ (Moody: more sizing planned publicly) |
| Built-in editor | ✅ |
| Local scripts | ✅ |
| Screen-share invisible | ✅ |
| Voice calibration | ⚠️ (meter only) |
| Mic selection | 🔲 |
| One-time purchase | N/A (open source) |
| Under 1 min setup | ⚠️ (permissions friction) |

---

## Target user stories (from Moody PRD)

1. **Founder pitching investors** — notch script, eye contact, invisible in Zoom share → blocked by S-02 until fixed.
2. **Coach live webinar** — voice-paced scroll, natural pauses → S-02 + S-03.
3. **Remote worker standup** — quick script, one-click start → S-01 + I-02 OK; S-02 needed for voice mode.
4. **Creator with Elgato prompter** — floating resizable window → D-02 OK; D-07 mirror flip missing.
5. **Privacy-conscious user** — local-only scripts → P-01 ✅.

---

## Success metrics (suggested)

| Metric | Target |
|--------|--------|
| Time to first prompter session | < 60 s after permissions |
| Speech Sync phrase advance rate | > 95% on 10-sentence test script |
| Screen-share leakage reports | 0 |
| Single-click start success | 100% without repeated clicks |

---

## Related docs

- [tasks.md](tasks.md) — implementation backlog
- [designs.md](designs.md) — UI specification
- [agents.md](agents.md) — architecture for contributors
- [PRD.md](PRD.md) — Moody reference PRD
