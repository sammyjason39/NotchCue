import Foundation

/// Plain-text vs. Markdown for script import/export. Inference is by filename
/// extension only — content sniffing is unnecessary for a teleprompter where
/// the body is the script either way.
enum ScriptTextFormat: Equatable {
    case plainText
    case markdown

    /// Infer the format from a filename extension (case-insensitive). Anything
    /// other than a Markdown extension is treated as plain text.
    static func from(fileExtension ext: String) -> ScriptTextFormat {
        switch ext.lowercased() {
        case "md", "markdown", "mdown", "mkd":
            return .markdown
        default:
            return .plainText
        }
    }

    var fileExtension: String {
        switch self {
        case .plainText: return "txt"
        case .markdown: return "md"
        }
    }
}

/// Pure import/export transforms for scripts. No AppKit, no file system, no
/// network — the caller owns reading/writing so storage stays local and this
/// logic stays unit-testable.
enum ScriptIO {
    /// Build a local `ScriptDocument` from imported file text.
    ///
    /// Title rules:
    /// - Markdown file whose first non-empty line is an ATX heading (`# Title`)
    ///   uses that heading text as the title; the body is kept verbatim so the
    ///   heading still reads in the prompter.
    /// - Otherwise the title is the filename without its extension (trimmed);
    ///   an empty result becomes "Imported Script".
    static func importDocument(fileName: String, contents: String) -> ScriptDocument {
        let format = ScriptTextFormat.from(fileExtension: (fileName as NSString).pathExtension)

        if format == .markdown, let heading = firstHeading(in: contents) {
            return ScriptDocument(title: heading, body: contents)
        }

        let base = (fileName as NSString).deletingPathExtension
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let title = base.isEmpty ? "Imported Script" : base
        return ScriptDocument(title: title, body: contents)
    }

    /// Serialize a script for export.
    /// - `.plainText`: the body verbatim.
    /// - `.markdown`: the body verbatim if it already starts with a heading,
    ///   otherwise a `# <title>` heading is prefixed so the export is a
    ///   well-formed Markdown document.
    static func exportText(for script: ScriptDocument, format: ScriptTextFormat) -> String {
        switch format {
        case .plainText:
            return script.body
        case .markdown:
            let leading = script.body.drop { $0 == "\n" || $0 == " " || $0 == "\t" }
            if leading.first == "#" {
                return script.body
            }
            return "# \(script.title)\n\n\(script.body)"
        }
    }

    /// First non-empty line parsed as an ATX heading (`#`…`######` + space).
    /// Returns the heading text, or nil if the first non-empty line is not a
    /// heading.
    private static func firstHeading(in contents: String) -> String? {
        for rawLine in contents.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            var hashes = 0
            for character in line {
                if character == "#" { hashes += 1 } else { break }
            }
            guard (1...6).contains(hashes) else { return nil }

            let afterHashes = line.dropFirst(hashes)
            guard let first = afterHashes.first, first == " " || first == "\t" else {
                return nil
            }
            let text = afterHashes.trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? nil : text
        }
        return nil
    }
}
