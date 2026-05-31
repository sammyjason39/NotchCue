import Foundation

/// Maps spoken words to position in the script.
struct ScriptAligner {
    private(set) var phrases: [Phrase] = []
    private(set) var allWords: [WordToken] = []
    private(set) var currentWordIndex: Int = 0

    struct Phrase: Identifiable, Equatable {
        let id: Int
        let text: String
        let startCharacter: Int
        let endCharacter: Int
        let firstWordIndex: Int
        let wordCount: Int

        var lastWordIndex: Int { firstWordIndex + wordCount - 1 }
    }

    struct WordToken {
        let word: String
        let phraseIndex: Int
        let characterIndex: Int
    }

    mutating func build(from script: String) {
        phrases = []
        allWords = []
        currentWordIndex = 0

        let chunks = Self.splitIntoPhrases(script)
        var wordIndex = 0

        for (id, chunk) in chunks.enumerated() {
            let words = Self.normalize(chunk.text)
            guard !words.isEmpty else { continue }

            let endChar = chunk.start + chunk.text.count

            phrases.append(Phrase(
                id: id,
                text: chunk.text,
                startCharacter: chunk.start,
                endCharacter: endChar,
                firstWordIndex: wordIndex,
                wordCount: words.count
            ))

            for (i, word) in words.enumerated() {
                let charIdx = chunk.start + Self.characterOffset(of: i, words: words, in: chunk.text)
                allWords.append(WordToken(word: word, phraseIndex: id, characterIndex: charIdx))
                wordIndex += 1
            }
        }
    }

    mutating func align(transcript: String) {
        guard !allWords.isEmpty else { return }

        let spoken = Self.normalize(transcript)
        guard !spoken.isEmpty else { return }

        // Match against the tail of the cumulative transcript to avoid drift.
        let tail = Array(spoken.suffix(20))
        let searchFrom = max(0, currentWordIndex - 2)
        let searchTo = min(allWords.count, currentWordIndex + 35)

        var bestEnd = currentWordIndex
        var bestScore = 0

        for endIndex in searchFrom..<searchTo {
            let score = matchScore(spoken: tail, scriptEndIndex: endIndex)
            if score > bestScore {
                bestScore = score
                bestEnd = endIndex + 1
            }
        }

        let minScore = tail.count >= 3 ? 2 : 1
        if bestScore >= minScore, bestEnd > currentWordIndex {
            currentWordIndex = min(bestEnd, allWords.count)
        }
    }

    /// Last phrase fully spoken (-1 if none finished yet).
    var completedPhraseIndex: Int {
        var completed = -1
        for phrase in phrases {
            if currentWordIndex > phrase.lastWordIndex {
                completed = phrase.id
            } else {
                break
            }
        }
        return completed
    }

    /// Phrase the user should read now.
    var activePhraseIndex: Int {
        min(completedPhraseIndex + 1, max(0, phrases.count - 1))
    }

    /// Scroll to keep the current spoken word in view; snap to next phrase when one finishes.
    var scrollCharacterIndex: Int {
        guard !phrases.isEmpty else { return 0 }

        let active = activePhraseIndex
        if completedPhraseIndex >= 0,
           active < phrases.count,
           currentWordIndex > phrases[completedPhraseIndex].lastWordIndex {
            return phrases[active].startCharacter
        }

        if currentWordIndex == 0 {
            return phrases[0].startCharacter
        }

        let spokenIdx = min(currentWordIndex - 1, allWords.count - 1)
        return allWords[spokenIdx].characterIndex
    }

    /// Phrases at or before this index render as "already read" (grey).
    var readThroughPhraseIndex: Int {
        completedPhraseIndex
    }

    /// How many words in the active phrase have been spoken (for partial grey).
    func spokenWordCount(in phraseIndex: Int) -> Int {
        guard phraseIndex < phrases.count else { return 0 }
        let phrase = phrases[phraseIndex]
        if phraseIndex < activePhraseIndex { return phrase.wordCount }
        if phraseIndex > activePhraseIndex { return 0 }
        return max(0, min(phrase.wordCount, currentWordIndex - phrase.firstWordIndex))
    }

    mutating func resetProgress() {
        currentWordIndex = 0
    }

    // MARK: - Matching

    private func matchScore(spoken: [String], scriptEndIndex: Int) -> Int {
        var score = 0
        var si = spoken.count - 1
        var wi = scriptEndIndex
        var skips = 0

        while si >= 0, wi >= 0, skips < 3 {
            if wordsMatch(spoken[si], allWords[wi].word) {
                score += 1
                si -= 1
                wi -= 1
                skips = 0
            } else if spoken[si].count <= 2 {
                si -= 1
                skips += 1
            } else if allWords[wi].word.count <= 2 {
                wi -= 1
                skips += 1
            } else {
                break
            }
        }
        return score
    }

    private func wordsMatch(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        if a.count <= 1, b.count <= 1 { return a == b }
        if a.count <= 2 || b.count <= 2 {
            return a == b || (a.hasPrefix(b) || b.hasPrefix(a))
        }
        if a.count <= 5, b.count <= 5 { return levenshtein(a, b) <= 1 }
        return levenshtein(a, b) <= 2
    }

    private func levenshtein(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var row = Array(0...b.count)
        for i in 1...a.count {
            var prev = row[0]
            row[0] = i
            for j in 1...b.count {
                let temp = row[j]
                row[j] = a[i - 1] == b[j - 1] ? prev : min(prev, row[j], row[j - 1]) + 1
                prev = temp
            }
        }
        return row[b.count]
    }

    // MARK: - Text processing

    private static func splitIntoPhrases(_ script: String) -> [(text: String, start: Int)] {
        var results: [(String, Int)] = []
        var current = ""
        var currentStart = 0
        var i = script.startIndex

        func flush(upTo end: String.Index) {
            let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                results.append((trimmed, currentStart))
            }
            current = ""
            if end < script.endIndex {
                currentStart = script.distance(from: script.startIndex, to: end)
            }
        }

        while i < script.endIndex {
            let ch = script[i]
            current.append(ch)

            if ".!?\n".contains(ch) {
                flush(upTo: script.index(after: i))
            } else if current.split(separator: " ").count >= 12, ch == " " {
                flush(upTo: script.index(after: i))
            }
            i = script.index(after: i)
        }

        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            results.append((current.trimmingCharacters(in: .whitespacesAndNewlines), currentStart))
        }

        return results
    }

    static func normalize(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "'", with: "'")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { word in
                switch word {
                case "im": return "i'm"
                case "dont": return "don't"
                case "cant": return "can't"
                case "wont": return "won't"
                case "its": return "it's"
                case "u": return "you"
                default: return word
                }
            }
    }

    private static func characterOffset(of wordIndex: Int, words: [String], in text: String) -> Int {
        var searchStart = text.startIndex
        for i in 0..<wordIndex {
            guard let range = text.range(of: words[i], options: .caseInsensitive, range: searchStart..<text.endIndex) else {
                continue
            }
            searchStart = range.upperBound
        }
        guard wordIndex < words.count,
              let range = text.range(of: words[wordIndex], options: .caseInsensitive, range: searchStart..<text.endIndex) else {
            return 0
        }
        return text.distance(from: text.startIndex, to: range.lowerBound)
    }
}

struct ScriptLayoutMap {
    let textSize: Double
    let prompterWidth: Double
    let lineSpacing: Double = 6

    var lineHeight: CGFloat {
        CGFloat(textSize * 1.4 + lineSpacing)
    }

    var charsPerLine: CGFloat {
        max(14, CGFloat(prompterWidth - 28) / CGFloat(textSize * 0.52))
    }

    func pixelOffset(forCharacterIndex index: Int, in text: String) -> CGFloat {
        guard index > 0 else { return 0 }
        let prefix = String(text.prefix(min(index, text.count)))
        let lines = CGFloat(prefix.count) / charsPerLine
        return lines * lineHeight
    }

    /// Offset to show phrase at top — uses character position in full script.
    func scrollOffset(forPhraseStartCharacter charIndex: Int, in fullScript: String) -> CGFloat {
        let raw = pixelOffset(forCharacterIndex: charIndex, in: fullScript)
        // Keep a little context above the current line.
        return max(0, raw - lineHeight * 0.5)
    }
}
