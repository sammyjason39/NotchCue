#!/usr/bin/env swift
import Foundation

// Standalone verification of the Speech Sync core logic.
//
// Unlike the previous placeholder (which always printed "OK"), this compiles the
// REAL `ScriptAligner` / `ScriptLayoutMap` source together with the assertions
// below and runs them. It needs only the base Swift toolchain (no Xcode/XCTest),
// so it is safe to run in CI and on machines without the full Xcode test stack.
//
// Exit code 0 = all checks passed, non-zero = at least one check failed.

let scriptPath = URL(fileURLWithPath: #filePath)
let repoRoot = scriptPath.deletingLastPathComponent().deletingLastPathComponent()
let alignerSource = repoRoot
    .appendingPathComponent("Sources/NotchCue/Services/ScriptAligner.swift")

guard FileManager.default.fileExists(atPath: alignerSource.path) else {
    FileHandle.standardError.write(Data("verify-logic: cannot find ScriptAligner.swift at \(alignerSource.path)\n".utf8))
    exit(2)
}

// Assertions compiled alongside the real aligner source. Kept here as the single
// place the standalone checks live; the production logic is never duplicated.
let checksSource = #"""
import Foundation

var failures = 0
func check(_ condition: Bool, _ message: String) {
    if condition {
        print("  PASS  \(message)")
    } else {
        failures += 1
        print("  FAIL  \(message)")
    }
}

let fixture = """
Welcome to Top Notch.
This is a simple test.
Read each sentence aloud now.
"""

// --- build ---
var aligner = ScriptAligner()
aligner.build(from: fixture)
check(aligner.phrases.count == 3, "build splits fixture on newlines into 3 lines (got \(aligner.phrases.count))")
check(aligner.allWords.count == 14, "build produces 14 word tokens (got \(aligner.allWords.count))")
check(aligner.currentWordIndex == 0, "build starts at word index 0")

// --- exact full transcript ---
do {
    var a = ScriptAligner(); a.build(from: fixture)
    a.align(transcript: "welcome to top notch this is a simple test read each sentence aloud now")
    check(a.currentWordIndex == 14, "exact transcript aligns to end (got \(a.currentWordIndex))")
    check(a.readThroughPhraseIndex == 2, "all phrases greyed at end (got \(a.readThroughPhraseIndex))")
}

// --- incremental, monotonic ---
do {
    var a = ScriptAligner(); a.build(from: fixture)
    let steps = [
        "welcome", "welcome to", "welcome to top notch",
        "welcome to top notch this is a",
        "welcome to top notch this is a simple test",
        "welcome to top notch this is a simple test read each sentence aloud now",
    ]
    var previous = 0
    var monotonic = true
    for step in steps {
        a.align(transcript: step)
        if a.currentWordIndex < previous { monotonic = false }
        previous = a.currentWordIndex
    }
    check(monotonic, "incremental alignment never regresses")
    check(a.currentWordIndex == 14, "incremental alignment reaches end (got \(a.currentWordIndex))")
}

// --- recognition restart ---
do {
    var a = ScriptAligner(); a.build(from: fixture)
    a.align(transcript: "welcome to top notch this is a simple")
    let before = a.currentWordIndex
    a.align(transcript: "test read each")
    check(a.currentWordIndex >= before, "recognition restart keeps progress (\(before) -> \(a.currentWordIndex))")
    a.align(transcript: "test read each sentence aloud now")
    check(a.currentWordIndex == 14, "alignment finishes after restart (got \(a.currentWordIndex))")
}

// --- skipped word tolerated ---
do {
    var a = ScriptAligner(); a.build(from: fixture)
    a.align(transcript: "welcome to top notch this is simple test")
    check(a.currentWordIndex >= 8, "a skipped short word does not stall (got \(a.currentWordIndex))")
}

// --- ASR substitution ---
do {
    var a = ScriptAligner(); a.build(from: "The quick brown fox jumps.")
    a.align(transcript: "the quick brown fax jumps")
    check(a.currentWordIndex == 5, "near-miss recognition still advances (got \(a.currentWordIndex))")
}

// --- scroll character index snaps to active phrase ---
do {
    var a = ScriptAligner(); a.build(from: fixture)
    let secondStart = a.phrases[1].startCharacter
    a.align(transcript: "welcome to top notch")
    check(a.scrollCharacterIndex == secondStart,
          "scroll target snaps to phrase 1 start after phrase 0 (got \(a.scrollCharacterIndex), expected \(secondStart))")
}

// --- sparse phrase ids (regression) ---
// A chunk that is only punctuation/symbols (e.g. a lone em dash) normalizes to
// zero words and is skipped. Phrase ids and word phraseIndex values are used as
// direct subscripts into `phrases`, so they must stay dense (== array position),
// otherwise scrollCharacterIndex / spokenWordCount trap once a phrase completes.
do {
    var a = ScriptAligner(); a.build(from: "—\nHello world.")
    check(a.phrases.count == 1, "lone em-dash chunk is dropped, leaving 1 phrase (got \(a.phrases.count))")
    check(a.phrases.first?.id == 0, "phrase ids stay dense after skipping an empty leading chunk")
    check(a.allWords.allSatisfy { $0.phraseIndex < a.phrases.count },
          "word phraseIndex is always a valid phrases[] subscript")
    a.align(transcript: "hello world")
    // The next two read phrases[...] by id; a sparse id would crash here.
    check(a.scrollCharacterIndex >= 0, "scrollCharacterIndex is safe with a skipped leading chunk")
    check(a.spokenWordCount(in: 0) == 2,
          "spokenWordCount is safe with a skipped leading chunk (got \(a.spokenWordCount(in: 0)))")
}

do {
    var a = ScriptAligner(); a.build(from: "First one.\n—\nSecond two.\n—\nThird three.")
    var dense = true
    for (i, p) in a.phrases.enumerated() where p.id != i { dense = false }
    check(dense, "interior empty chunks keep phrase ids dense")
    check(a.phrases.count >= 3, "three real sentences survive interim em-dash chunks (got \(a.phrases.count))")
    a.align(transcript: "first one second two third three")
    _ = a.scrollCharacterIndex
    for i in 0..<a.phrases.count { _ = a.spokenWordCount(in: i) }
    check(true, "reading every id-keyed accessor with interior gaps does not trap")
}

// --- normalization ---
check(ScriptAligner.normalize("Hello, World!") == ["hello", "world"], "normalize lowercases and strips punctuation")
check(ScriptAligner.normalize("im dont") == ["i'm", "don't"], "normalize expands apostrophe-less contractions")
check(ScriptAligner.normalize("Don't stop, I'm here") == ["don't", "stop", "i'm", "here"],
      "normalize keeps apostrophe contractions intact")
check(ScriptAligner.normalize("Don\u{2019}t stop") == ScriptAligner.normalize("Don't stop"),
      "normalize treats curly apostrophe like straight")

// --- contraction alignment parity ---
do {
    var a = ScriptAligner(); a.build(from: "I'm ready. Don't wait.")
    a.align(transcript: "im ready dont wait")
    check(a.currentWordIndex == 4, "apostrophe-less transcript matches apostrophe script (got \(a.currentWordIndex))")
    check(a.readThroughPhraseIndex == 0, "one editor row greys when the whole line is finished (got \(a.readThroughPhraseIndex))")
}

// --- layout map ---
let map = ScriptLayoutMap(textSize: 18, prompterWidth: 420)
let longText = String(repeating: "word ", count: 200)
check(map.pixelOffset(forCharacterIndex: 0, in: longText) == 0, "layout pixel offset is 0 at start")
var prev: CGFloat = -1
var layoutMonotonic = true
for idx in stride(from: 0, through: 800, by: 80) {
    let off = map.pixelOffset(forCharacterIndex: idx, in: longText)
    if off < prev { layoutMonotonic = false }
    prev = off
}
check(layoutMonotonic, "layout pixel offset is monotonic")
check(map.scrollOffset(forPhraseStartCharacter: 600, in: longText) > map.scrollOffset(forPhraseStartCharacter: 100, in: longText),
      "layout scroll offset grows deeper into script")
let narrow = ScriptLayoutMap(textSize: 48, prompterWidth: 60)
check(narrow.charsPerLine >= 14, "layout charsPerLine has a floor for narrow panels")

// --- acceptance script (manual QA fixture from Speech Sync plan) ---
do {
    let script = """
First sentence is here.
Second sentence should appear next.
Third sentence is the final test.
"""
    var a = ScriptAligner(); a.build(from: script)
    check(a.phrases.count == 3, "acceptance script splits into 3 lines")
    a.align(transcript: "first sentence is here")
    check(a.readThroughPhraseIndex == 0, "line 1 grey after speaking (got \(a.readThroughPhraseIndex))")
    check(a.activePhraseIndex == 1, "active moves to line 2 (got \(a.activePhraseIndex))")
    a.align(transcript: "first sentence is here second sentence should appear next")
    check(a.readThroughPhraseIndex == 1, "line 2 grey after speaking (got \(a.readThroughPhraseIndex))")
    a.align(transcript: "first sentence is here second sentence should appear next third sentence is the final test")
    check(a.readThroughPhraseIndex == 2, "all lines grey at end (got \(a.readThroughPhraseIndex))")
}

print("")
if failures == 0 {
    print("verify-logic: ALL CHECKS PASSED")
    exit(0)
} else {
    print("verify-logic: \(failures) CHECK(S) FAILED")
    exit(1)
}
"""#

let tempDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("top notch-verify-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tempDir) }

let alignerCopy = tempDir.appendingPathComponent("aligner.swift")
let mainFile = tempDir.appendingPathComponent("main.swift")
let binary = tempDir.appendingPathComponent("verify")

try FileManager.default.copyItem(at: alignerSource, to: alignerCopy)
try checksSource.write(to: mainFile, atomically: true, encoding: .utf8)

func run(_ launchPath: String, _ arguments: [String]) -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: launchPath)
    process.arguments = arguments
    do {
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    } catch {
        FileHandle.standardError.write(Data("verify-logic: failed to launch \(launchPath): \(error)\n".utf8))
        return 127
    }
}

print("verify-logic: compiling real ScriptAligner/ScriptLayoutMap with standalone checks…")
let compileStatus = run("/usr/bin/xcrun", ["swiftc", alignerCopy.path, mainFile.path, "-o", binary.path])
guard compileStatus == 0 else {
    FileHandle.standardError.write(Data("verify-logic: compilation failed (status \(compileStatus))\n".utf8))
    exit(compileStatus == 0 ? 1 : compileStatus)
}

print("verify-logic: running checks\n")
let runStatus = run(binary.path, [])
exit(runStatus)
