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
        // Dense phrase index. Chunks that normalize to zero words (e.g. a lone
        // "—" or "...") are skipped, so the raw `enumerated()` offset would be
        // sparse. `phrase.id` and `WordToken.phraseIndex` are used as array
        // subscripts into `phrases`, so they MUST stay equal to the phrase's
        // position in `phrases` — otherwise `phrases[completedPhraseIndex]`
        // and `spokenWordCount(in:)` index out of bounds and crash.
        var phraseIndex = 0

        for chunk in chunks {
            let words = Self.normalize(chunk.text)
            guard !words.isEmpty else { continue }

            let endChar = chunk.start + chunk.text.count

            phrases.append(Phrase(
                id: phraseIndex,
                text: chunk.text,
                startCharacter: chunk.start,
                endCharacter: endChar,
                firstWordIndex: wordIndex,
                wordCount: words.count
            ))

            for (i, word) in words.enumerated() {
                let charIdx = chunk.start + Self.characterOffset(of: i, words: words, in: chunk.text)
                allWords.append(WordToken(word: word, phraseIndex: phraseIndex, characterIndex: charIdx))
                wordIndex += 1
            }
            phraseIndex += 1
        }
    }

    mutating func align(transcript: String) {
        guard !allWords.isEmpty else { return }

        let spoken = Self.normalize(transcript)
        guard !spoken.isEmpty else { return }

        // Fast path: as soon as the transcript tail matches the next script
        // word(s), advance — one matching word is enough (no 2-word minimum).
        var newIndex = forwardMatchEnd(spoken: spoken, from: currentWordIndex)

        // Recovery path: backward tail match after recognizer restarts or drift.
        let tail = Array(spoken.suffix(24))
        let searchFrom = max(0, newIndex - 2)
        let searchTo = min(allWords.count, newIndex + 40)

        var bestEnd = newIndex
        var bestScore = 0

        for endIndex in searchFrom..<searchTo {
            let score = matchScore(spoken: tail, scriptEndIndex: endIndex)
            if score > bestScore {
                bestScore = score
                bestEnd = endIndex + 1
            }
        }

        let minScore = tail.count >= 3 ? 2 : 1
        if bestScore >= minScore {
            newIndex = max(newIndex, min(bestEnd, allWords.count))
        }

        if newIndex > currentWordIndex {
            currentWordIndex = newIndex
        }
    }

    /// Longest run of script words at `start` that matches the end of `spoken`.
    private func forwardMatchEnd(spoken: [String], from start: Int) -> Int {
        guard start < allWords.count, !spoken.isEmpty else { return start }

        let maxLen = min(allWords.count - start, spoken.count, 14)
        guard maxLen > 0 else { return start }

        for len in stride(from: maxLen, through: 1, by: -1) {
            guard len <= spoken.count else { continue }
            let spokenSuffix = Array(spoken.suffix(len))
            var matched = true
            for i in 0..<len where !matchesAtPosition(spoken: spokenSuffix[i], scriptIndex: start + i) {
                matched = false
                break
            }
            if matched {
                return start + len
            }
        }
        return start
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

    /// Scroll target for the active line only — stays fixed until the line is
    /// finished, then jumps to the next (sentence-by-sentence, not word-by-word).
    var scrollCharacterIndex: Int {
        guard !phrases.isEmpty else { return 0 }
        let active = min(activePhraseIndex, phrases.count - 1)
        return phrases[active].startCharacter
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

    /// Advance one script word at a time as fresh recognition tokens arrive
    /// (from `SFTranscriptionSegment` updates). This updates grey state earlier
    /// than waiting for the full cumulative transcript string to stabilize.
    mutating func advanceThroughRecognizedWords(_ words: [String]) {
        for word in words {
            guard currentWordIndex < allWords.count else { break }
            if matchesAtCurrentPosition(word) {
                currentWordIndex += 1
            }
        }
    }

    /// Whether `spoken` completes (or strongly prefixes) the script word at
    /// `currentWordIndex` — used for low-latency per-word grey, not global fuzzy match.
    private func matchesAtCurrentPosition(_ spoken: String) -> Bool {
        guard currentWordIndex < allWords.count else { return false }
        return matchesAtPosition(spoken: spoken, scriptIndex: currentWordIndex)
    }

    private func matchesAtPosition(spoken: String, scriptIndex: Int) -> Bool {
        guard scriptIndex < allWords.count else { return false }
        let script = allWords[scriptIndex].word
        if wordsMatch(spoken, script) { return true }
        return inProgressPrefixMatch(spoken: spoken, script: script)
    }

    /// Partial recognition often emits a prefix before the full word ("wel" → "welcome").
    private func inProgressPrefixMatch(spoken: String, script: String) -> Bool {
        guard spoken.count >= 2, script.count >= 3 else { return false }
        if script.hasPrefix(spoken) { return true }
        if spoken.count >= 3, spoken.hasPrefix(script) { return true }
        return false
    }

    // MARK: - Diagnostics

    /// Read-only snapshot of the core alignment state used to diagnose Speech Sync.
    /// Purely derived from existing state; reading it never mutates the aligner.
    struct Diagnostics: Equatable {
        let phraseCount: Int
        let wordCount: Int
        let currentWordIndex: Int
        let completedPhraseIndex: Int
        let activePhraseIndex: Int
        let readThroughPhraseIndex: Int
        let scrollCharacterIndex: Int
    }

    var diagnostics: Diagnostics {
        Diagnostics(
            phraseCount: phrases.count,
            wordCount: allWords.count,
            currentWordIndex: currentWordIndex,
            completedPhraseIndex: completedPhraseIndex,
            activePhraseIndex: activePhraseIndex,
            readThroughPhraseIndex: readThroughPhraseIndex,
            scrollCharacterIndex: scrollCharacterIndex
        )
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

    /// One phrase per line the author typed. Breaks only on newline — not on
    /// periods or word count — so a single editor row stays one flowing block
    /// in the prompter (SwiftUI wraps long lines naturally).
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

            if ch == "\r" {
                i = script.index(after: i)
                continue
            }

            if ch == "\n" {
                flush(upTo: script.index(after: i))
                i = script.index(after: i)
                continue
            }

            if current.isEmpty {
                currentStart = script.distance(from: script.startIndex, to: i)
            }
            current.append(ch)
            i = script.index(after: i)
        }

        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            results.append((current.trimmingCharacters(in: .whitespacesAndNewlines), currentStart))
        }

        return results
    }

    static func normalize(_ text: String) -> [String] {
        // Tokenize on whitespace/punctuation but keep apostrophes that sit
        // *inside* a word, so contractions ("don't", "i'm") stay one token and
        // tokenize identically whether the source used a straight ('), curly (’),
        // or backtick (`) apostrophe. The previous implementation split on every
        // non-alphanumeric, turning "don't" into ["don", "t"] and making script
        // and transcript words mismatch.
        let lowered = text.lowercased()
        var tokens: [String] = []
        var current = ""

        func flush() {
            guard !current.isEmpty else { return }
            // Drop any leading/trailing apostrophes left after tokenizing
            // (e.g. a stray quote or a possessive "dogs'" -> "dogs").
            while current.hasPrefix("'") { current.removeFirst() }
            while current.hasSuffix("'") { current.removeLast() }
            if !current.isEmpty { tokens.append(current) }
            current = ""
        }

        for scalar in lowered.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                current.unicodeScalars.append(scalar)
            } else if scalar == "'" || scalar == "\u{2019}" || scalar == "`" {
                // Keep an apostrophe only when it joins two word characters.
                if current.isEmpty { continue }
                current.append("'")
            } else {
                flush()
            }
        }
        flush()

        return tokens.map(expandContraction)
    }

    /// Map common apostrophe-less ASR spellings onto the script's contraction form.
    private static func expandContraction(_ word: String) -> String {
        switch word {
        case "im": return "i'm"
        case "dont": return "don't"
        case "cant": return "can't"
        case "wont": return "won't"
        case "its": return "it's"
        case "thats": return "that's"
        case "lets": return "let's"
        case "ive": return "i've"
        case "youre": return "you're"
        case "theres": return "there's"
        case "u": return "you"
        default: return word
        }
    }

    private static func characterOffset(of wordIndex: Int, words: [String], in text: String) -> Int {
        var searchStart = text.startIndex
        for i in 0..<wordIndex {
            if let range = text.range(of: searchToken(words[i]), options: .caseInsensitive, range: searchStart..<text.endIndex) {
                searchStart = range.upperBound
            }
        }
        guard wordIndex < words.count else { return 0 }
        // Search the leading alphanumeric run rather than the normalized token:
        // a normalized word can carry an apostrophe or contraction expansion
        // ("i'm") that the raw text spells differently ("Im"/"I’m").
        if let range = text.range(of: searchToken(words[wordIndex]), options: .caseInsensitive, range: searchStart..<text.endIndex) {
            return text.distance(from: text.startIndex, to: range.lowerBound)
        }
        // Last resort: keep positions non-decreasing instead of snapping to 0.
        return text.distance(from: text.startIndex, to: searchStart)
    }

    /// Leading alphanumeric run of a normalized token, used to locate it in the
    /// original (un-normalized) script text.
    private static func searchToken(_ word: String) -> String {
        var prefix = ""
        for scalar in word.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                prefix.unicodeScalars.append(scalar)
            } else {
                break
            }
        }
        return prefix.isEmpty ? word : prefix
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
