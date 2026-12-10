// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// The copy of an email the instance kept, which is HTML without its links, turned into text a
/// person reads: paragraphs kept, formatting dropped, nothing that runs or loads. No web view or
/// HTML engine is involved, so nothing can be fetched. See `specs/019-account-logs/research.md`, R6.
enum EmailText {
    /// Elements whose content is not text to read.
    private static let hiddenElements = ["head", "style", "script", "title"]
    /// Elements after which a line ends.
    private static let blockElements = [
        "p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "tr", "table", "blockquote", "ul", "ol", "section", "article",
    ]
    private static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "rsaquo": "›", "lsaquo": "‹",
        "raquo": "»", "laquo": "«", "hellip": "…", "mdash": "—", "ndash": "–", "rsquo": "’", "lsquo": "‘",
        "rdquo": "”", "ldquo": "“", "copy": "©", "middot": "·", "bull": "•", "euro": "€",
    ]

    static func plain(fromHTML html: String) -> String {
        var text = html
        for element in hiddenElements {
            text = text.replacing(Regex(verbatimElement: element), with: "")
        }
        // Cells of a row side by side, rows and blocks on lines of their own.
        text = text.replacing(#/<\/t[dh]\s*>/#.ignoresCase(), with: " ")
        text = text.replacing(#/<br\s*\/?>/#.ignoresCase(), with: "\n")
        for element in blockElements {
            text = text.replacing(Regex(closing: element), with: "\n\n")
        }
        text = text.replacing(#/<li\b[^>]*>/#.ignoresCase(), with: "• ")
        text = text.replacing(#/<[^>]*>/#, with: "")
        text = decodeEntities(text)
        return tidy(text)
    }

    /// `&amp;`, `&#39;`, `&#x2014;`… as the characters they stand for; an unknown one stays as written.
    static func decodeEntities(_ text: String) -> String {
        text.replacing(#/&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);/#) { match in
            let name = String(match.output.1)
            if name.hasPrefix("#x") || name.hasPrefix("#X") {
                return UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
                    ?? String(match.output.0)
            }
            if name.hasPrefix("#") {
                return UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? String(match.output.0)
            }
            return namedEntities[name] ?? String(match.output.0)
        }
    }

    /// Spaces collapsed within lines, at most one empty line between paragraphs, no space around.
    private static func tidy(_ text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\r" || $0 == "\u{00A0}" }).joined(separator: " ")
        }
        var kept: [String] = []
        for line in lines where !(line.isEmpty && (kept.last?.isEmpty ?? true)) {
            kept.append(line)
        }
        while kept.last?.isEmpty == true {
            kept.removeLast()
        }
        return kept.joined(separator: "\n")
    }
}

private extension Regex where Output == Substring {
    /// `<name …>…</name>`, across lines, whatever the case.
    init(verbatimElement name: String) {
        // The names are constants of this file, so the pattern is always valid.
        self = (try? Regex("(?is)<\(name)\\b[^>]*>.*?</\(name)\\s*>", as: Substring.self)) ?? #/(?!)/#
    }

    /// `</name>`, whatever the case.
    init(closing name: String) {
        self = (try? Regex("(?i)</\(name)\\s*>", as: Substring.self)) ?? #/(?!)/#
    }
}
