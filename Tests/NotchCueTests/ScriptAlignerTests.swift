import Foundation
import XCTest
@testable import NotchCue

/// Coverage for the transcript-to-script alignment core (the most likely
/// failure point for Speech Sync). These tests are the diagnostic harness:
/// they pin down what currently works and explicitly reproduce what does not,
/// so Phase 2 has an unambiguous target.
final class ScriptAlignerTests: XCTestCase {

    private let fixture = """
        Welcome to Top Notch.
        This is a simple test.
        Read each sentence aloud now.
        """

    private func builtAligner(_ script: String? = nil) -> ScriptAligner {
        var aligner = ScriptAligner()
        aligner.build(from: script ?? fixture)
        return aligner
    }

    // MARK: - build

    func testBuildSplitsSentencesIntoPhrases() {
        let aligner = builtAligner()
        XCTAssertEqual(aligner.phrases.count, 3)
        XCTAssertEqual(aligner.allWords.count, 14)
        XCTAssertEqual(aligner.currentWordIndex, 0)
    }

    func testBuildAssignsPhraseWordCounts() {
        let aligner = builtAligner()
        XCTAssertEqual(aligner.phrases.map(\.wordCount), [4, 5, 5])
        XCTAssertEqual(aligner.phrases[0].firstWordIndex, 0)
        XCTAssertEqual(aligner.phrases[1].firstWordIndex, 4)
        XCTAssertEqual(aligner.phrases[2].firstWordIndex, 9)
        XCTAssertEqual(aligner.phrases[2].lastWordIndex, 13)
    }

    func testBuildCharacterIndicesAreMonotonic() {
        let aligner = builtAligner()
        var previous = -1
        for token in aligner.allWords {
            XCTAssertGreaterThanOrEqual(token.characterIndex, previous,
                                        "word character indices must not move backwards")
            previous = token.characterIndex
        }
    }

    func testLongRunWithoutNewlinesStaysSinglePhrase() {
        // One editor row stays one phrase; wrapping is visual only.
        let script = Array(repeating: "alpha", count: 24).joined(separator: " ")
        let aligner = builtAligner(script)
        XCTAssertEqual(aligner.phrases.count, 1)
        XCTAssertEqual(aligner.allWords.count, 24)
    }

    func testPeriodsOnSameLineDoNotSplitPhrases() {
        let script = "Hello world. This is fine. Still one row."
        let aligner = builtAligner(script)
        XCTAssertEqual(aligner.phrases.count, 1)
        XCTAssertEqual(aligner.phrases[0].text, script)
    }

    func testNewlinesSplitPhrases() {
        let script = "Line one.\nLine two.\nLine three."
        let aligner = builtAligner(script)
        XCTAssertEqual(aligner.phrases.count, 3)
        XCTAssertEqual(aligner.phrases.map(\.text), ["Line one.", "Line two.", "Line three."])
    }

    // MARK: - alignment: happy path

    func testExactFullTranscriptAlignsToEnd() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch this is a simple test read each sentence aloud now")
        XCTAssertEqual(aligner.currentWordIndex, 14)
        XCTAssertEqual(aligner.readThroughPhraseIndex, 2)
        XCTAssertEqual(aligner.activePhraseIndex, 2)
    }

    func testAdvanceThroughRecognizedWordsUsesPrefixMatch() {
        var aligner = builtAligner()
        aligner.advanceThroughRecognizedWords(["wel"])
        XCTAssertEqual(aligner.currentWordIndex, 1,
                       "partial recognition prefix should grey the current word sooner")
    }

    func testAdvanceThroughRecognizedWordsProcessesAddedTokens() {
        var aligner = builtAligner()
        aligner.advanceThroughRecognizedWords(["wel"])
        aligner.advanceThroughRecognizedWords(["come"])
        XCTAssertGreaterThanOrEqual(aligner.currentWordIndex, 1)
    }

    func testSingleWordInTranscriptAdvancesImmediately() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome")
        XCTAssertEqual(aligner.currentWordIndex, 1, "one matching tail word should advance by one")
        aligner.align(transcript: "welcome to")
        XCTAssertEqual(aligner.currentWordIndex, 2)
    }

    func testIncrementalTranscriptsAdvanceMonotonically() {
        var aligner = builtAligner()
        let steps = [
            "welcome",
            "welcome to",
            "welcome to top notch",
            "welcome to top notch this",
            "welcome to top notch this is a",
            "welcome to top notch this is a simple test",
            "welcome to top notch this is a simple test read each",
            "welcome to top notch this is a simple test read each sentence aloud now",
        ]
        var previous = 0
        for step in steps {
            aligner.align(transcript: step)
            XCTAssertGreaterThanOrEqual(aligner.currentWordIndex, previous,
                                        "alignment must never regress on growing transcript")
            previous = aligner.currentWordIndex
        }
        XCTAssertEqual(aligner.currentWordIndex, 14)
    }

    func testReadThroughGreysCompletedPhrasesOnly() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch")
        XCTAssertEqual(aligner.readThroughPhraseIndex, 0, "first sentence finished should grey")
        XCTAssertEqual(aligner.activePhraseIndex, 1, "second sentence becomes active")

        aligner.align(transcript: "welcome to top notch this is a simple test")
        XCTAssertEqual(aligner.readThroughPhraseIndex, 1)
        XCTAssertEqual(aligner.activePhraseIndex, 2)
    }

    func testScrollCharacterIndexSnapsToActivePhraseStart() {
        var aligner = builtAligner()
        let firstStart = aligner.phrases[0].startCharacter
        let secondStart = aligner.phrases[1].startCharacter

        XCTAssertEqual(aligner.scrollCharacterIndex, firstStart)

        aligner.align(transcript: "welcome to top notch")
        XCTAssertEqual(aligner.scrollCharacterIndex, secondStart,
                       "after finishing phrase 0 scroll target should be phrase 1 start")
    }

    func testSpokenWordCountTracksPartialActivePhrase() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch this is")
        // Phrase 0 fully read; phrase 1 ("this is a simple test") partially read.
        XCTAssertEqual(aligner.spokenWordCount(in: 0), 4)
        let partial = aligner.spokenWordCount(in: 1)
        XCTAssertGreaterThan(partial, 0)
        XCTAssertLessThan(partial, aligner.phrases[1].wordCount)
        XCTAssertEqual(aligner.spokenWordCount(in: 2), 0)
    }

    // MARK: - alignment: real-speech robustness

    func testSkippedWordIsTolerated() {
        var aligner = builtAligner()
        // Speaker drops "a" from "this is a simple test".
        aligner.align(transcript: "welcome to top notch this is simple test")
        XCTAssertGreaterThanOrEqual(aligner.currentWordIndex, 8,
                                    "a single skipped short word should not stall alignment")
    }

    func testAsrSubstitutionMatchesViaFuzzyDistance() {
        var aligner = builtAligner("The quick brown fox jumps.")
        aligner.align(transcript: "the quick brown fax jumps")
        XCTAssertEqual(aligner.currentWordIndex, 5,
                       "near-miss recognition (fax->fox) should still advance")
    }

    func testRecognitionRestartContinuesFromProgress() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch this is a simple")
        let beforeRestart = aligner.currentWordIndex
        XCTAssertGreaterThan(beforeRestart, 0)

        // Recognizer restarts: cumulative transcript resets to a short fresh string.
        aligner.align(transcript: "test read each")
        XCTAssertGreaterThanOrEqual(aligner.currentWordIndex, beforeRestart,
                                    "a recognition restart must not lose alignment progress")

        aligner.align(transcript: "test read each sentence aloud now")
        XCTAssertEqual(aligner.currentWordIndex, 14)
    }

    func testResetProgressReturnsToStart() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch this is")
        XCTAssertGreaterThan(aligner.currentWordIndex, 0)
        aligner.resetProgress()
        XCTAssertEqual(aligner.currentWordIndex, 0)
        XCTAssertEqual(aligner.readThroughPhraseIndex, -1)
    }

    // MARK: - edge cases

    func testEmptyScriptIsSafe() {
        var aligner = builtAligner("")
        aligner.align(transcript: "anything at all")
        XCTAssertEqual(aligner.currentWordIndex, 0)
        XCTAssertTrue(aligner.phrases.isEmpty)
        XCTAssertEqual(aligner.scrollCharacterIndex, 0)
    }

    func testEmptyTranscriptDoesNotAdvance() {
        var aligner = builtAligner()
        aligner.align(transcript: "")
        XCTAssertEqual(aligner.currentWordIndex, 0)
    }

    // MARK: - sparse phrase ids (regression)

    /// A chunk made only of punctuation/symbols (e.g. a lone em dash) normalizes
    /// to zero words and is skipped during `build`. Phrase ids and
    /// `WordToken.phraseIndex` are used as direct subscripts into `phrases`, so
    /// they must stay *dense* (equal to array position). Before the fix this
    /// produced a sparse id and crashed in `scrollCharacterIndex` /
    /// `spokenWordCount` once the leading phrase completed.
    func testLeadingNonWordChunkKeepsPhraseIdsDense() {
        var aligner = ScriptAligner()
        aligner.build(from: "—\nHello world.")

        XCTAssertEqual(aligner.phrases.count, 1)
        XCTAssertEqual(aligner.phrases.first?.id, 0,
                       "phrase ids must be dense after skipping an empty leading chunk")
        XCTAssertEqual(aligner.allWords.map(\.phraseIndex), [0, 0],
                       "word tokens must reference the dense phrase index, not the raw chunk index")

        aligner.align(transcript: "hello world")
        XCTAssertEqual(aligner.currentWordIndex, 2)
        XCTAssertEqual(aligner.readThroughPhraseIndex, 0)
        XCTAssertEqual(aligner.activePhraseIndex, 0)
        // Both of these subscript phrases[...] by id; a sparse id would trap.
        XCTAssertGreaterThanOrEqual(aligner.scrollCharacterIndex, 0)
        XCTAssertEqual(aligner.spokenWordCount(in: 0), 2)
    }

    func testInteriorNonWordChunksKeepPhraseIdsDense() {
        var aligner = ScriptAligner()
        aligner.build(from: "First one.\n—\nSecond two.\n—\nThird three.")

        XCTAssertEqual(aligner.phrases.map(\.id), Array(0..<aligner.phrases.count),
                       "phrase ids must equal their array positions even with interior empty chunks")
        for token in aligner.allWords {
            XCTAssertLessThan(token.phraseIndex, aligner.phrases.count,
                              "every word's phraseIndex must be a valid phrases[] subscript")
        }
        XCTAssertGreaterThanOrEqual(aligner.phrases.count, 3,
                                    "the three real sentences must survive the interim em-dash chunks")

        // Drive to the end; reading every id-keyed accessor must not trap.
        aligner.align(transcript: "first one second two third three")
        _ = aligner.scrollCharacterIndex
        for index in 0..<aligner.phrases.count {
            _ = aligner.spokenWordCount(in: index)
        }
    }

    // MARK: - normalization

    func testNormalizeLowercasesAndStripsPunctuation() {
        XCTAssertEqual(ScriptAligner.normalize("Hello, World!"), ["hello", "world"])
    }

    func testNormalizeExpandsContractionsSpokenWithoutApostrophe() {
        // ASR commonly emits "dont"/"im"; these should map to the script forms.
        XCTAssertEqual(ScriptAligner.normalize("im dont cant wont its u"),
                       ["i'm", "don't", "can't", "won't", "it's", "you"])
    }

    /// Fixed in Phase 2: apostrophe contractions stay a single token so the
    /// script and the transcript tokenize identically.
    func testNormalizeKeepsApostropheContractionsTogether() {
        XCTAssertEqual(ScriptAligner.normalize("Don't stop, I'm here"),
                       ["don't", "stop", "i'm", "here"])
    }

    func testNormalizeTreatsCurlyApostropheLikeStraight() {
        // ASR/keyboards often emit a curly right single quote (U+2019).
        XCTAssertEqual(ScriptAligner.normalize("Don\u{2019}t stop"),
                       ScriptAligner.normalize("Don't stop"))
    }

    func testNormalizeStripsPossessiveTrailingApostrophe() {
        XCTAssertEqual(ScriptAligner.normalize("the dogs' bowls"),
                       ["the", "dogs", "bowls"])
    }

    func testContractionPhraseTokenizesConsistentlyForBuildAndTranscript() {
        // A script line with an apostrophe contraction must produce the same
        // word count whether read from the script or a matching transcript,
        // otherwise grey/scroll state desyncs.
        var aligner = ScriptAligner()
        aligner.build(from: "Don't stop now.")
        XCTAssertEqual(aligner.phrases.first?.wordCount, 3,
                       "contraction should count as one word: don't / stop / now")

        aligner.align(transcript: "don't stop now")
        XCTAssertEqual(aligner.currentWordIndex, 3)
        XCTAssertEqual(aligner.readThroughPhraseIndex, 0)
    }

    func testApostropheLessTranscriptMatchesApostropheScript() {
        // Script written with apostrophe, spoken/recognized without one.
        var aligner = ScriptAligner()
        aligner.build(from: "I'm ready. Don't wait.")
        aligner.align(transcript: "im ready dont wait")
        XCTAssertEqual(aligner.currentWordIndex, 4,
                       "apostrophe-less ASR output should still reach the end")
        XCTAssertEqual(aligner.readThroughPhraseIndex, 0,
                       "one editor row greys when the whole line is finished")
    }

    // MARK: - diagnostics snapshot

    func testDiagnosticsSnapshotReflectsAlignmentState() {
        var aligner = builtAligner()
        aligner.align(transcript: "welcome to top notch this is")
        let diag = aligner.diagnostics
        XCTAssertEqual(diag.phraseCount, 3)
        XCTAssertEqual(diag.wordCount, 14)
        XCTAssertEqual(diag.currentWordIndex, aligner.currentWordIndex)
        XCTAssertEqual(diag.readThroughPhraseIndex, aligner.readThroughPhraseIndex)
        XCTAssertEqual(diag.activePhraseIndex, aligner.activePhraseIndex)
        XCTAssertEqual(diag.scrollCharacterIndex, aligner.scrollCharacterIndex)
    }

    // MARK: - acceptance script (plan manual QA fixture)

    func testAcceptanceScriptGreysAndAdvancesLineByLine() {
        let script = """
        First sentence is here.
        Second sentence should appear next.
        Third sentence is the final test.
        """
        var aligner = ScriptAligner()
        aligner.build(from: script)
        XCTAssertEqual(aligner.phrases.count, 3)

        aligner.align(transcript: "first sentence is here")
        XCTAssertEqual(aligner.readThroughPhraseIndex, 0)
        XCTAssertEqual(aligner.activePhraseIndex, 1)

        aligner.align(transcript: "first sentence is here second sentence should appear next")
        XCTAssertEqual(aligner.readThroughPhraseIndex, 1)
        XCTAssertEqual(aligner.activePhraseIndex, 2)

        aligner.align(transcript: """
            first sentence is here second sentence should appear next third sentence is the final test
            """)
        XCTAssertEqual(aligner.currentWordIndex, aligner.allWords.count)
        XCTAssertEqual(aligner.readThroughPhraseIndex, 2)
    }
}
