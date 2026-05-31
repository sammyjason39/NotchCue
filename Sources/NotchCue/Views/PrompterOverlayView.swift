import SwiftUI

private struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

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
                }
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            controlChrome
        }
        .background(Color.black.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var controlChrome: some View {
        HStack(spacing: 8) {
            if appState.settings.showVoiceMeter {
                PrompterVoiceBar(
                    monitor: appState.voiceMonitor,
                    threshold: appState.settings.effectiveSpeechThreshold(),
                    settings: appState.settings
                )
            }

            Button {
                clickPaused.toggle()
                appState.scrollEngine.setPaused(clickPaused)
            } label: {
                Image(systemName: clickPaused ? "pause.circle.fill" : "play.circle")
                    .foregroundStyle(.white.opacity(0.9))
            }
            .buttonStyle(.plain)
            .help("Pause / resume")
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

    private let readColor = Color(white: 0.42)
    private let upcomingColor = Color(white: 0.88)

    var body: some View {
        GeometryReader { proxy in
            VStack(alignment: .leading, spacing: 10) {
                if phrases.isEmpty {
                    Text(" ")
                        .font(.system(size: textSize))
                } else {
                    ForEach(phrases) { phrase in
                        phraseView(phrase)
                    }
                }
            }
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
        let parts = phrase.text.split(separator: " ", omittingEmptySubsequences: false)

        if spoken <= 0 || spoken >= parts.count {
            Text(phrase.text)
                .font(.system(size: textSize, weight: .semibold, design: .rounded))
                .foregroundStyle(activeColor)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            (
                Text(parts.prefix(spoken).joined(separator: " ") + " ")
                    .foregroundStyle(readColor)
                + Text(parts.dropFirst(spoken).joined(separator: " "))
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
