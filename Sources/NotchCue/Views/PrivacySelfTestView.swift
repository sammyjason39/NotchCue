import SwiftUI

/// Centralized, testable copy for the screen-share privacy self-test. Kept as a
/// pure model so the wording is verifiable and lives in one place.
enum PrivacySelfTest {
    struct Step: Identifiable, Equatable {
        let id: Int
        let title: String
        let detail: String
    }

    static let steps: [Step] = [
        Step(
            id: 1,
            title: "Show the test overlay",
            detail: "Tap “Show Test Overlay”. A bright Top Notch banner appears on screen using the same private window mode as the prompter."
        ),
        Step(
            id: 2,
            title: "Start a screen share",
            detail: "Open Zoom or FaceTime and share your entire screen (not just a window) following the steps below."
        ),
        Step(
            id: 3,
            title: "Check what participants see",
            detail: "Look at the shared view — ideally on a second device or a test call. The Top Notch banner should be invisible to everyone but you."
        ),
        Step(
            id: 4,
            title: "Confirm and finish",
            detail: "If the banner does not appear in the share, screen-share hiding is working. Tap “Hide Test Overlay”, then Done."
        )
    ]

    static let zoomInstructions: [String] = [
        "In Zoom, click the green “Share Screen” button (or press ⇧⌘S).",
        "Choose “Desktop” / your full screen, then click Share.",
        "Confirm the Top Notch banner is NOT visible in the shared screen preview or to participants.",
        "Click “Stop Share” when finished."
    ]

    static let faceTimeInstructions: [String] = [
        "Start or join a FaceTime call.",
        "Click the SharePlay button in the FaceTime controls, then “Share My Screen”.",
        "Choose “Share Screen” (the entire display).",
        "Confirm the Top Notch banner is NOT visible to the other participants."
    ]

    static let bannerText: String =
        "Top Notch privacy test overlay — if you can see this box in your shared "
        + "screen or recording, screen-share hiding is NOT working."
}

struct PrivacySelfTestView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Screen-Share Privacy Test")
                    .font(.largeTitle.bold())

                Text("Top Notch marks its prompter window as private so it stays out of screen recordings and shares. Use this test to verify that on your machine.")
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(PrivacySelfTest.steps) { step in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "\(step.id).circle.fill")
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.title).font(.headline)
                                Text(step.detail)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    if appState.windowManager.isPrivacyTestVisible {
                        Button("Hide Test Overlay") {
                            appState.stopPrivacyTest()
                        }
                    } else {
                        Button("Show Test Overlay") {
                            appState.startPrivacyTest()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Spacer()
                }

                instructionGroup(title: "Verify in Zoom", lines: PrivacySelfTest.zoomInstructions)
                instructionGroup(title: "Verify in FaceTime", lines: PrivacySelfTest.faceTimeInstructions)

                HStack {
                    Spacer()
                    Button("Done") {
                        appState.stopPrivacyTest()
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
        }
        .frame(width: 560, height: 620)
        .onDisappear {
            // Never leave the bright overlay floating once the sheet is gone.
            appState.stopPrivacyTest()
        }
    }

    private func instructionGroup(title: String, lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Label(line, systemImage: "checkmark.shield")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// The bright banner shown on the private test panel. Its only job is to be very
/// visible on your own screen so its ABSENCE from a share is obvious.
struct PrivacyTestBannerView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "eye.slash.fill")
                .font(.system(size: 40, weight: .bold))
            Text(PrivacySelfTest.bannerText)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.black)
        .padding(28)
        .frame(maxWidth: 520)
        .background(Color.yellow)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.red, lineWidth: 4)
        )
        .shadow(radius: 12)
    }
}
