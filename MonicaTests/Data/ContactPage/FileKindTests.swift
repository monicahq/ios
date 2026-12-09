// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation
@testable import Monica
import Testing

/// What a file's tile and line say.
struct FileKindTests {
    private func file(_ name: String, _ type: String? = nil, size: Int? = nil) -> TemplateFile {
        TemplateFile(id: "f", name: name, mimeType: type, size: size, content: nil)
    }

    @Test func `the extension is in capitals, four letters at most`() {
        #expect(file("lease.pdf").fileExtension == "PDF")
        #expect(file("wedding-menu.docx").fileExtension == "DOCX")
        #expect(file("archive.tar.gz").fileExtension == "GZ")
        #expect(file("README").fileExtension == nil)
        #expect(file("notes.markdown").fileExtension == nil)
    }

    @Test func `the kind comes from the type, else from the extension`() {
        #expect(file("x", "application/pdf").kind == .pdf)
        #expect(file("menu.docx").kind == .word)
        #expect(file("x", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet").kind == .excel)
        #expect(file("deck.pptx").kind == .powerpoint)
        #expect(file("x", "image/png").kind == .image)
        #expect(file("x", "text/plain").kind == .text)
        #expect(file("x.zip").kind == .archive)
        #expect(file("song.mp3", "audio/mpeg").kind == .other("MP3"))
        #expect(file("blob").kind == .other(nil))
    }

    @Test func `the line says the kind and the size, in the person's language`() {
        let english = Locale(identifier: "en")
        let french = Locale(identifier: "fr")

        #expect(file("lease.pdf", "application/pdf", size: 245_760).line(locale: english) == "PDF · 246 kB")
        #expect(file("lease.pdf", "application/pdf", size: 245_760).line(locale: french) == "PDF · 246\u{202F}ko")
        #expect(file("blob", size: nil).line(locale: english) == "File")
        #expect(file("blob").line(locale: french) == "Fichier")
    }

    @Test func `the tile shows the extension, a PDF without one says so`() {
        #expect(file("lease.pdf").tileText == "PDF")
        #expect(file("lease", "application/pdf").tileText == "PDF")
        #expect(file("blob").tileText == nil)
    }
}
