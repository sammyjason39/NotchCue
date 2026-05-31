# NotchCue — Design Specification

Visual and interaction design for NotchCue, aligned with [Moody](https://moody.mjarosz.com/)’s “invisible confidence tool” positioning while keeping NotchCue’s open, native-macOS identity.

---

## Design principles

1. **Glanceable** — High contrast, large type, minimal chrome. The presenter reads in peripheral vision while looking at the camera.
2. **Invisible to the audience** — Prompter never competes with shared content; dark translucent panel, no heavy shadows in capture.
3. **Voice-first** — When Speech Sync is on, the UI should prove the app hears you (meter, transcript hint, phrase progress) before you trust scroll.
4. **One-click present** — From script to prompter in one action after permissions; no wizard blocking every session.
5. **Local & private** — No accounts, no sync indicators, no “cloud saved” affordances.

---

## Moody reference (what we emulate)

| Moody trait | Design intent for NotchCue |
|-------------|----------------------------|
| Script at notch / camera | Top-center strip hugging menu bar + notch safe area |
| Clean sans-serif, high contrast | System rounded font, white/yellow on near-black |
| Voice “beam” meter | Horizontal capsule bar, green when active |
| Read vs unread text | **Moody dims/greys completed lines** — mandatory for NotchCue |
| Pause on hover | Hover over prompter body pauses scroll (NotchCue: **not yet on body**) |
| Minimal floating chrome | Small pause + mic widget, draggable background |
| Under-1-minute setup | Skip countdown by default; calibration optional |

---

## Window modes

### Notch mode (default)

```
┌─────────────────────────────────────────────── screen top
│ ▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓ │  menu bar
│         ┌─────────────────────────┐         │
│         │  [mic] [pause]            │         │  prompter panel
│         │  Sentence one still hot.  │         │  (420×120 default)
│         │  Next sentence waiting…   │         │
│         └─────────────────────────┘         │
│              ▲ camera / notch                 │
└───────────────────────────────────────────────
```

- **Position:** Horizontally centered; Y = below menu bar + notch safe inset.
- **Size:** User-configurable width 280–800, height 80–400 (Settings).
- **Panel:** Borderless, floating level, all Spaces, `sharingType = .none`.

### Floating mode

- Same panel component; position from `floatingOriginX/Y` (persisted).
- Movable by window background drag.
- Resizable via panel style mask.
- For external teleprompter / non-notch Macs.

---

## Prompter overlay anatomy

```
┌─────────────────────────────────────────┐
│ [mic bar 72px]              [pause btn] │  control chrome (top-trailing)
│                                         │
│  Grey sentence already read fully.      │  readThroughIndex ≤ phrase.id
│  Partial grey rest still active here.   │  active phrase: spoken prefix grey
│  **Bright active words to speak now.**  │  activeColor (default #FFFFFF)
│  Upcoming sentence in soft white.       │  upcomingColor (white 0.88)
│                                         │
└─────────────────────────────────────────┘
  background: black @ 78% opacity
  corner radius: 10pt
  border: white @ 12% opacity, 1pt
```

### Text states (Speech Sync)

| State | Color | Weight | Trigger |
|-------|-------|--------|---------|
| Completed phrase | `#6B6B6B` (~white 0.42) | Medium | `phrase.id ≤ readThroughPhraseIndex` |
| Active — spoken words | Same grey | Semibold | Partial word count in active phrase |
| Active — remaining | User text color (Settings) | Semibold | Current phrase |
| Upcoming | `#E0E0E0` (~white 0.88) | Medium | Future phrases |

### Manual mode

All text uses active color until scroll moves it out of view; no phrase grey progression (future: optional karaoke mode).

---

## Main application window

```
┌──────────────┬────────────────────────────────────────┐
│ Scripts      │  Title field                    [Save] │
│ ─────────    │  ┌──────────────────────────────────┐  │
│ Welcome      │  │ Script body (TextEditor)         │  │
│ My pitch     │  │                                  │  │
│              │  └──────────────────────────────────┘  │
│ [+ New]      │  Voice Input Panel (level + status)    │
│              │  [▶ Start Prompter]  Mode │ Scroll │ …  │
│ status bar   │                                        │
└──────────────┴────────────────────────────────────────┘
```

- **NavigationSplitView:** Script list (leading), editor (detail).
- **Primary action:** Large bordered prominent **Start Prompter** in editor (not toolbar-only).
- **Toolbar:** Start/Stop duplicate for keyboard users.
- **Status:** Caption in list footer (`statusMessage`).

---

## Voice input panel

Purpose: prove mic + speech pipeline before and during sessions.

| Element | Behavior |
|---------|----------|
| Mic label + status pill | Green when speaking or transcript syncing |
| Level bar | Gradient fill; orange threshold marker |
| Footer | Device name, mode hint, debug line (phrase # / transcript tail) |
| Border | Green when speech active; orange if not listening |

**Design debt:** Footer debug text (`levelDebugText`) should become user-friendly “Phrase 3 of 12” in production.

---

## Onboarding (Voice Calibration)

Modal sheet, 520pt wide:

1. Measure silence (3s)
2. Speak naturally (3s)
3. Done → dismiss

**Skip** sets Manual scroll mode. Calibration affects **mic threshold**, not speech-to-script alignment today — copy should say so to avoid false expectations.

---

## Settings

Grouped form, 460pt wide:

- **Prompter Appearance:** text size, color swatches, window W/H, voice meter toggle
- **Scrolling:** speed, countdown 0–10s, mic sensitivity
- **Voice Calibration:** status + Recalibrate
- **Privacy:** local storage + screen-share invisibility explanation

Live preview: window dimension / display mode changes call `PrompterWindowManager.updateFrame`.

---

## Countdown overlay

Full-window dim + centered numeral (96pt bold). Blocks editor interaction only on main window; prompter may already be visible depending on launch order (design: countdown should complete before panel shows — verify).

---

## Color tokens

| Token | Value | Usage |
|-------|-------|-------|
| `prompterBackground` | `black.opacity(0.78)` | Panel fill |
| `prompterBorder` | `white.opacity(0.12)` | Panel stroke |
| `readText` | `Color(white: 0.42)` | Completed script |
| `upcomingText` | `Color(white: 0.88)` | Future script |
| `activeText` | User hex (default `#FFFFFF`) | Current words |
| Preset swatches | `#FFFFFF`, `#FFFF00`, `#00FF88`, `#66CCFF`, `#FF8866` | Settings picker |

---

## Typography

- **Prompter:** `.system(size: textSize, design: .rounded)` — 12–36 pt
- **Editor:** matches `textSize` setting
- **UI chrome:** system default / subheadline / caption

Line spacing in prompter: 10pt between phrases; internal layout uses ~1.4× line height in scroll calculations.

---

## Motion & scroll

| Mode | Motion |
|------|--------|
| Speech Sync | Snap to next phrase on completion; smooth catch-up between phrases (~120 px/s × speed) |
| Manual | Continuous scroll at 40 px/s × speed |
| Nudge | ±40 px via Shift+↑/↓ |
| Pause | Click pause icon; hover-pause on body **planned** (Moody parity) |

---

## Accessibility (target)

- [ ] Reduce motion: disable snap, slower scroll
- [ ] VoiceOver labels on Start/Stop and pause
- [ ] Minimum 4.5:1 contrast for active text on panel (white on black: pass)
- [ ] Keyboard-only path: ⇧⌘R start, ⌘. stop, shortcuts in Prompter menu

---

## Screen-share verification UX (future)

Settings → “Test screen share privacy” button that opens a one-line instruction modal: “Share this screen in Zoom/FaceTime — confirm prompter is hidden.” Moody relies on OS `NSWindow.sharingType`; same mechanism here.

---

## Design backlog (Moody-inspired)

1. Hover-pause on prompter text area (not just button)
2. Trackpad scroll wheel support during session
3. “Beam” animation on voice meter (Moody marketing visual)
4. Per-display prompter placement picker
5. Mirror / flip text for physical teleprompter rigs
6. Compact “presentation mode” hiding main window
7. Phrase progress ring or thin progress bar under active sentence

---

## Related docs

- [features.md](features.md)
- [tasks.md](tasks.md)
- [agents.md](agents.md)
