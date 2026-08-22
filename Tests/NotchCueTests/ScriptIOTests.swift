import Foundation
import XCTest
@testable import NotchCue

/// Pure import/export transforms. These pin the title-derivation and Markdown
/// heading rules that the file panels depend on, with no file system involved.
final class ScriptIOTests: XCTestCase {

    func testFormatInferenceFromExtension() {
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: "md"), .markdown)
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: "MD"), .markdown)
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: "markdown"), .markdown)
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: "txt"), .plainText)
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: "rtf"), .plainText)
        XCTAssertEqual(ScriptTextFormat.from(fileExtension: ""), .plainText)
    }

    func testImportPlainTextUsesFilenameAsTitle() {
        let doc = ScriptIO.importDocument(fileName: "My Talk.txt", contents: "Line one.\nLine two.")
        XCTAssertEqual(doc.title, "My Talk")
        XCTAssertEqual(doc.body, "Line one.\nLine two.")
    }

    func testImportMarkdownWithHeadingUsesHeadingTitleAndKeepsBody() {
        let contents = "# Keynote Open\n\nThanks for being here today."
        let doc = ScriptIO.importDocument(fileName: "draft.md", contents: contents)
        XCTAssertEqual(doc.title, "Keynote Open")
        XCTAssertEqual(doc.body, contents, "the heading stays in the body so it still reads in the prompter")
    }

    func testImportMarkdownWithLeadingBlankLineStillFindsHeading() {
        let contents = "\n\n##   Spaced Heading   \nBody text."
        let doc = ScriptIO.importDocument(fileName: "x.md", contents: contents)
        XCTAssertEqual(doc.title, "Spaced Heading")
    }

    func testImportMarkdownWithoutHeadingFallsBackToFilename() {
        let doc = ScriptIO.importDocument(fileName: "notes.md", contents: "Just a paragraph, no heading.")
        XCTAssertEqual(doc.title, "notes")
    }

    func testImportHashWithoutSpaceIsNotAHeading() {
        let doc = ScriptIO.importDocument(fileName: "tag.md", contents: "#hashtag not a heading")
        XCTAssertEqual(doc.title, "tag", "a hash without a following space is not an ATX heading")
    }

    func testImportEmptyFilenameUsesPlaceholderTitle() {
        let doc = ScriptIO.importDocument(fileName: "", contents: "content")
        XCTAssertEqual(doc.title, "Imported Script")
    }

    func testExportPlainTextIsBodyVerbatim() {
        let script = ScriptDocument(title: "T", body: "Body only.\nSecond line.")
        XCTAssertEqual(ScriptIO.exportText(for: script, format: .plainText), "Body only.\nSecond line.")
    }

    func testExportMarkdownPrefixesHeadingWhenMissing() {
        let script = ScriptDocument(title: "My Script", body: "First paragraph.")
        let text = ScriptIO.exportText(for: script, format: .markdown)
        XCTAssertEqual(text, "# My Script\n\nFirst paragraph.")
    }

    func testExportMarkdownLeavesExistingHeadingAlone() {
        let script = ScriptDocument(title: "Ignored", body: "# Already Has One\n\nBody.")
        let text = ScriptIO.exportText(for: script, format: .markdown)
        XCTAssertEqual(text, "# Already Has One\n\nBody.", "must not double up the heading")
    }
}
