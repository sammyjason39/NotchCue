import Foundation

/// Pure decision logic for how the prompter should start, deliberately free of
/// any AppKit / AVFoundation permission machinery so it can be unit-tested
/// without microphone or Speech Recognition entitlements.
///
/// It answers three questions for a launch:
///  1. Does this scroll mode need microphone / speech permission at all?
///  2. Given the runtime facts gathered at launch, can Speech Sync actually
///     drive the session, or must it fall back to manual scrolling?
///  3. What status line should the user see once the prompter is on screen?
///
/// Manual scrolling never requires permission and is never voice-driven; only
/// Speech Sync does, and even then a denied/unavailable recognizer degrades to
/// manual scroll rather than blocking the presentation.
enum PrompterStartPlan {
    /// Hint shown when Speech Sync degrades to manual scroll, so the user knows
    /// the controls that still work.
    static let manualControlsHint = "Scrolling manually — ⌘↑/↓ adjusts speed, ⌘. stops."

    /// Manual scrolling needs neither the microphone nor speech authorization;
    /// only Speech Sync (voice mode) does.
    static func requiresVoiceCapture(scrollMode: ScrollMode) -> Bool {
        scrollMode == .voice
    }

    /// Decide whether Speech Sync is unavailable for this session.
    ///
    /// Voice mode falls back to manual when the microphone is not capturing (no
    /// audio can reach the recognizer) or recognition did not start (denied /
    /// no on-device model and cloud off). Manual mode is never voice-driven, so
    /// it is never "voice sync unavailable".
    static func voiceSyncUnavailable(
        scrollMode: ScrollMode,
        microphoneCapturing: Bool,
        speechRecognitionStarted: Bool
    ) -> Bool {
        guard scrollMode == .voice else { return false }
        return !(microphoneCapturing && speechRecognitionStarted)
    }

    /// Status line shown once the prompter is on screen. When Speech Sync fell
    /// back to manual, prefer the speech reason, then the microphone reason, and
    /// always append the manual-controls hint so the session stays usable.
    static func statusMessage(
        scrollMode: ScrollMode,
        voiceSyncUnavailable: Bool,
        speechErrorMessage: String?,
        microphoneErrorMessage: String?
    ) -> String {
        if voiceSyncUnavailable {
            let reason = firstNonEmpty(speechErrorMessage, microphoneErrorMessage)
                ?? "Speech recognition unavailable"
            return "\(reason) \(manualControlsHint)"
        }
        return scrollMode == .voice
            ? "Read aloud — finished sentences turn grey and scroll forward"
            : "Prompter running"
    }

    /// First message that is both non-nil and not blank after trimming, so a
    /// stray empty error string never produces a dangling "  Scrolling…" line.
    private static func firstNonEmpty(_ candidates: String?...) -> String? {
        for candidate in candidates {
            if let value = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        return nil
    }
}
