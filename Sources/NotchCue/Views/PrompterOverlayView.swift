import SwiftUI

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Measured top-edge Y position of each phrase within the prompter content,
/// keyed by phrase id. This replaces character-count estimation: it reflects
/// real text wrapping, font metrics, and spacing, so Speech Sync scrolls to
/// where the active sentence actually is.
private struct PhraseOffsetsKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private let prompterContentSpace = "notchcue.prompter.content"

struct PrompterOverlayView: View {
    @ObservedObject var appState: AppState
    @State private var clickPaused = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PhrasePrompterView(
                phrases: appState.speechSync.phrases,
                readThroughIndex: appState.speechSync.readThroughPhraseIndex,
                activeIndex: appState.speechSync.activePhraseIndex,
                spokenWordCount: { appState.speechSync.spokenWordCount(in: $0) },
                offset: appState.scrollEngine.offset,
                textSize: appState.settings.textSize,
                activeColor: appState.settings.textColor,
                onContentHeightChange: { height in
                    if height > 0 {
                        appState.contentHeight = height
                    }
                },
                onPhraseOffsetsChange: { offsets in
                    appState.updatePhraseOffsets(offsets)
                }
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            // Mirror only the scrolling text for beam-splitter glass — never the
            // control chrome, which must stay readable and clickable. Gated to
            // floating mode by `effectiveMirror*`.
            .scaleEffect(
                x: appState.settings.effectiveMirrorHorizontal ? -1 : 1,
                y: appState.settings.effectiveMirrorVertical ? -1 : 1
            )

            controlChrome
        }
        .background(Color.black.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            // Hover pause is transient and independent of the click pause: the
            // reader can rest the pointer on the script to hold it, and moving
            // away resumes — unless they also pressed the pause button.
            appState.scrollEngine.setHoverPaused(hovering)
        }
    }

    @ViewBuilder
    private var controlChrome: some View {
        HStack(spacing: 8) {
            if appState.settings.showVoiceMeter {
                PrompterVoiceBar(
                    monitor: appState.voiceMonitor,
                    threshold: appState.settings.effectiveSpeechThreshold(),
                    settings: appState.settings,
                    isSynced: appState.speechSync.hasMatchedScript
                )
            }

            Button {
                clickPaused.toggle()
                appState.scrollEngine.setClickPaused(clickPaused)
            } label: {
                Image(systemName: clickPaused ? "pause.circle.fill" : "play.circle")
                    .foregroundStyle(.white.opacity(0.9))
            }
            .buttonStyle(.plain)
            .help(clickPaused ? "Resume scrolling" : "Pause scrolling")
        }
        .padding(8)
    }
}

struct PhrasePrompterView: View {
    let phrases: [ScriptAligner.Phrase]
    let readThroughIndex: Int
    let activeIndex: Int
    let spokenWordCount: (Int) -> Int
    let offset: CGFloat
    let textSize: Double
    let activeColor: Color
    let onContentHeightChange: (CGFloat) -> Void
    let onPhraseOffsetsChange: ([Int: CGFloat]) -> Void

    private let readColor = Color(white: 0.42)
    private let upcomingColor = Color(white: 0.88)

    var body: some View {
        GeometryReader { proxy in
            // Only newline-separated script lines get vertical gap; words on the
            // same editor row stay in one Text and wrap together.
            VStack(alignment: .leading, spacing: 4) {
                if phrases.isEmpty {
                    Text(" ")
                        .font(.system(size: textSize))
                } else {
                    ForEach(phrases) { phrase in
                        phraseView(phrase)
                            .background(phraseOffsetReader(phrase))
                    }
                }
            }
            .coordinateSpace(name: prompterContentSpace)
            .background(
                GeometryReader { inner in
                    Color.clear.preference(key: ContentHeightKey.self, value: inner.size.height)
                }
            )
            .offset(y: -offset)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
            .onPreferenceChange(ContentHeightKey.self) { height in
                onContentHeightChange(height)
            }
            .onPreferenceChange(PhraseOffsetsKey.self) { offsets in
                onPhraseOffsetsChange(offsets)
            }
        }
    }

    /// Reports each phrase's top edge in the content coordinate space. Because
    /// the space is declared on the VStack (before `.offset`), these values are
    /// stable as the content scrolls.
    private func phraseOffsetReader(_ phrase: ScriptAligner.Phrase) -> some View {
        GeometryReader { geo in
            Color.clear.preference(
                key: PhraseOffsetsKey.self,
                value: [phrase.id: geo.frame(in: .named(prompterContentSpace)).minY]
            )
        }
    }

    @ViewBuilder
    private func phraseView(_ phrase: ScriptAligner.Phrase) -> some View {
        if phrase.id <= readThroughIndex {
            Text(phrase.text)
                .font(.system(size: textSize, weight: .medium, design: .rounded))
                .foregroundStyle(readColor)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else if phrase.id == activeIndex {
            activePhraseText(phrase)
        } else {
            Text(phrase.text)
                .font(.system(size: textSize, weight: .medium, design: .rounded))
                .foregroundStyle(upcomingColor)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func activePhraseText(_ phrase: ScriptAligner.Phrase) -> some View {
        let spoken = spokenWordCount(phrase.id)
        let words = ScriptAligner.normalize(phrase.text)

        if spoken <= 0 || spoken >= words.count {
            Text(phrase.text)
                .font(.system(size: textSize, weight: .semibold, design: .rounded))
                .foregroundStyle(activeColor)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            let greyPart = words.prefix(spoken).joined(separator: " ")
            let activePart = words.dropFirst(spoken).joined(separator: " ")
            (
                Text(greyPart + " ")
                    .foregroundStyle(readColor)
                + Text(activePart)
                    .foregroundStyle(activeColor)
            )
            .font(.system(size: textSize, weight: .semibold, design: .rounded))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

}

struct CountdownOverlayView: View {
    let value: Int

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            Text("\(value)")
                .font(.system(size: 96, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
    }
}
