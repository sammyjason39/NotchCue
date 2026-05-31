# Product Requirements Document: Moody

**Product:** Moody — Smart Teleprompter for Mac (Notch)  
**Source:** [moody.mjarosz.com](https://moody.mjarosz.com/)  
**Version analyzed:** Marketing site + purchase page (May 2026)  
**Document type:** PRD derived from public product positioning (not from source code)

---

## 1. Executive Summary

**Moody** is a native **macOS teleprompter** application that displays your script **adjacent to your webcam**—primarily leveraging the **MacBook notch**—so you can read your lines while maintaining **natural eye contact** during Zoom calls, video recordings, and live presentations.

Its core differentiators are **voice-activated scrolling**, **invisibility during screen sharing**, **local-only script storage**, and a **one-time $29 purchase** with no subscription.

---

## 2. Problem Statement

People who present on camera regularly face:

- **Broken eye contact** — glancing away from the lens to read notes or a separate window
- **Lost place mid-script** — stumbling, pausing awkwardly, or restarting sections
- **Unpolished delivery** — sounding like they're reading rather than speaking naturally

Traditional solutions (physical teleprompters, generic text windows, sticky notes) are either cumbersome, misaligned with the camera, or visible to the audience. Moody addresses the gap: **read your script without looking like you're reading.**

---

## 3. Product Vision

> **Say exactly what you meant to say** — your notes live right next to your camera, invisible to everyone but you.

**Value proposition:** Deliver presentations smoothly and confidently; maintain eye contact; never lose your place.

---

## 4. Target Users

| Segment | Primary Use Cases |
|--------|-------------------|
| **Content creators** | YouTube, social video, course recordings |
| **Founders / SaaS** | Product demos, investor pitches, all-hands |
| **Coaches & educators** | Webinars, live sessions, online courses |
| **Agencies & studios** | Client pitches, case study videos |
| **Consultants & trainers** | Workshops, strategic presentations |
| **Remote workers** | Standups, team updates on video |
| **Job seekers** | Video interview preparation |
| **Sales teams** | Product demos and pitches |

**Claimed traction:** 450+ creators (per marketing site).

---

## 5. Platform & Technical Requirements

| Requirement | Detail |
|-------------|--------|
| **Operating system** | macOS **14.7 or later** |
| **Processor** | Intel and Apple Silicon Macs |
| **Ideal hardware** | MacBook **with display notch** (primary experience) |
| **Windows / Linux** | **Not planned** — built for macOS notch integration |
| **Distribution** | Direct purchase via Payhip; ~34MB ZIP download |
| **Privacy model** | All script content stays **on-device**; no cloud upload |

---

## 6. Core User Journey (Onboarding)

Marketing describes a **under-one-minute** setup:

1. **Voice calibration** — App "learns your voice" (microphone selection + calibration in Settings; can be redone anytime).
2. **Add script** — Paste or write content in the built-in editor.
3. **Present** — Prompter appears at camera; scroll via voice or manual control.

---

## 7. Feature Catalog

### 7.1 Display Modes

| Feature | Description | Priority |
|---------|-------------|----------|
| **Notch prompter mode** | Script rendered in/around the **MacBook notch**, aligned with built-in camera | P0 |
| **Floating window mode** | Movable, resizable overlay **anywhere** on screen | P0 |
| **External / classic teleprompter** | Floating mode supports traditional mirror/Elgato-style setups | P1 |
| **Multi-display** | Works on screen launched from; visible across **Spaces**; stays **on top of fullscreen apps** | P1 |
| **Multi-camera** | Built-in, external webcam, and mirrorless camera setups (per third-party reviews) | P1 |

### 7.2 Scrolling & Playback Control

| Feature | Description |
|---------|-------------|
| **Voice-activated scroll** | Text advances while you speak; **pauses when you pause** |
| **Manual scroll** | Trackpad scroll during presentation |
| **Speed control** | Adjust pace live; set default speed in Settings |
| **Keyboard shortcuts** | **Shift + arrow keys** for flow without mouse |
| **Hover pause** | Hover over prompter → instant pause/resume; click icon for longer pause |
| **Recovery controls** | If you lose your place: pause, manual scroll, or keyboard shortcuts |

### 7.3 Presentation Aids

| Feature | Description |
|---------|-------------|
| **Countdown timer** | Pre-roll countdown before you start presenting |
| **Voice visual feedback** | Visual "beam" responds to mic volume for pacing/monitoring |
| **Typography** | Clean, high-contrast text optimized for glance reading |
| **Text size** | Adjustable |
| **Text color** | User-selectable |
| **Prompter/window size** | Adjustable in floating mode; FAQ notes some window sizing **planned** for future update |

### 7.4 Content Management

| Feature | Description |
|---------|-------------|
| **Built-in script editor** | Create and edit presentation scripts inside Moody |
| **Script library** | Local storage on Mac (no cloud sync marketed) |

### 7.5 Privacy & Discretion

| Feature | Description |
|---------|-------------|
| **Screen-share invisibility** | Prompter **not visible** to others during screen sharing or in screenshots |
| **Local-only data** | No script upload; no data collection of script content |
| **Owner-only visibility** | Only the presenter sees the overlay |

### 7.6 Settings & System Integration

| Setting | Purpose |
|---------|---------|
| **Microphone selection** | Required for reliable voice-activated scroll |
| **Voice calibration** | Train sensitivity to user's voice; redo anytime in Settings |
| **Microphone sensitivity** | Mitigate false triggers from background noise |
| **Default scroll speed** | Baseline pace before live adjustments |

**Environmental note:** Loud ambient noise can trigger false scrolling; headphones recommended.

---

## 8. Functional Requirements

### FR-1: Notch-Aligned Prompter

- System SHALL display script text adjacent to the primary camera on notch-equipped MacBooks.
- System SHALL optimize readability at conversational reading distance.

### FR-2: Voice-Driven Autoscroll

- System SHALL advance script in sync with detected speech.
- System SHALL pause scrolling when speech stops.
- System SHALL allow manual override at any time.

### FR-3: Manual Override

- Users SHALL pause, resume, scroll, and adjust speed without leaving presentation context.

### FR-4: Discreet Overlay

- During screen capture/sharing, prompter SHALL remain visible only to the local user.

### FR-5: Script Authoring

- Users SHALL create, edit, and load scripts within the application.

### FR-6: Customization

- Users SHALL configure text size, color, scroll speed, and (where supported) window geometry.

### FR-7: Multi-Environment Support

- App SHALL run on macOS 14.7+ on Intel and Apple Silicon.
- App SHALL support floating placement for non-notch or external prompter workflows.

---

## 9. Non-Functional Requirements

| Category | Requirement |
|----------|-------------|
| **Performance** | Lightweight; minimal, distraction-free UI |
| **Reliability** | Voice scroll depends on mic selection + completed calibration |
| **Privacy** | No cloud dependency for script content |
| **Usability** | Setup target: under one minute for typical user |
| **Support** | Direct developer support; 7-day post-purchase help for setup issues |

---

## 10. Business Model

| Item | Detail |
|------|--------|
| **Pricing** | **$29 one-time** (per marketing site at time of analysis) |
| **Billing** | No subscription; no recurring fees |
| **Updates** | Free updates "forever" (marketing claim) |
| **Competitive framing** | vs. $10–20/month competitors with cloud-stored scripts |

---

## 11. Competitive Differentiation

| Capability | Moody | Typical Alternatives |
|------------|-------|----------------------|
| Camera alignment | Notch-native placement | Separate window or hardware rig |
| Voice sync | Yes | Often manual-only scrolling |
| Screen share stealth | Yes | Often visible to audience |
| Data residency | Local Mac only | Often cloud-based |
| Price model | One-time $29 | Monthly SaaS ($120–240/year) |

---

## 12. Out of Scope (Explicit)

- **Windows / Linux** clients
- **Cloud sync / team collaboration** on scripts
- **Subscription billing tier** (by current positioning)
- **Enterprise admin / SSO**
- **Mobile teleprompter**

---

## 13. Known Limitations & Roadmap Signals

From FAQ and public reviews:

- **Window size control** — partially available; fuller control noted as **planned**
- **Background noise** — can interfere with voice activation; sensitivity settings + headphones help
- **Non-notch Macs** — floating mode works; primary notch alignment benefit reduced
- **Voice scroll reliability** — requires correct microphone + completed voice calibration

---

## 14. Success Metrics (Suggested)

| Metric | Rationale |
|--------|-----------|
| Time-to-first-presentation | Validates "ready in under a minute" claim |
| % sessions using voice vs. manual scroll | Measures core differentiator adoption |
| Support tickets related to mic/calibration | Known friction area from user reviews |
| Refund rate within 7-day window | Proxy for setup compatibility |
| Weekly active usage (on-camera professionals) | Fit for stated personas |

---

## 15. User Stories

1. **As a founder**, I want my pitch script in the notch so investors see steady eye contact during demos.
2. **As a coach**, I want voice-paced scrolling so I can pause naturally during live Q&A without touching the keyboard.
3. **As a remote worker**, I want the prompter invisible in screen share so teammates never see my notes.
4. **As a video creator with an Elgato prompter**, I want a floating, resizable window I can position for mirror-based setups.
5. **As a privacy-conscious user**, I want all scripts stored only on my Mac with no cloud upload.

---

## 16. Summary: What Moody Can Do

**Moody is a Mac-native teleprompter that:**

1. Shows scripts **at the camera** (notch-first, floating window as alternative).
2. Scrolls **with your voice** or via manual/keyboard control.
3. Stays **hidden from your audience** during screen sharing.
4. Lets you **write and store scripts locally** with rich customization (size, color, speed, countdown, voice meter).
5. Works across **video calls, recordings, multi-monitor, and classic prompter hardware** setups.
6. Sells as a **simple, private, one-time-purchase** tool for anyone who presents on camera regularly.

---

## References

- Product site: https://moody.mjarosz.com/
- Purchase page: https://payhip.com/b/7Sgfc
- Press: [The Verge](https://www.theverge.com/tech/875382/moody-telepromter-mac-notch)

---

*This PRD reflects publicly marketed capabilities and third-party coverage. It is not verified against the application binary or source code.*
