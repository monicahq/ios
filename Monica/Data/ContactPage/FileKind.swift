// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import Foundation

/// What kind of file a field holds, for its tile and its line ("PDF · 240 KB"). See
/// `specs/010-contact-page-fields/research.md`, R7.
enum FileKind: Hashable {
    case pdf, word, excel, powerpoint, image, text, archive
    /// Any other kind: its extension, when the name has one.
    case other(String?)
}

extension TemplateFile {
    /// The name's extension in capitals, four letters at most ("PDF", "DOCX"); nil without one.
    var fileExtension: String? {
        let parts = name.split(separator: ".")
        guard parts.count > 1, let last = parts.last, last.count <= 4, last.allSatisfy({ $0.isLetter || $0.isNumber })
        else { return nil }
        return last.uppercased()
    }

    var kind: FileKind {
        let type = mimeType?.lowercased() ?? ""
        let ext = fileExtension?.lowercased() ?? ""
        if type == "application/pdf" || ext == "pdf" {
            return .pdf
        }
        if type.contains("wordprocessing") || type == "application/msword" || ["doc", "docx", "odt", "rtf"].contains(ext) {
            return .word
        }
        if type.contains("spreadsheet") || type == "application/vnd.ms-excel" || ["xls", "xlsx", "ods", "csv"].contains(ext) {
            return .excel
        }
        if type.contains("presentation") || type == "application/vnd.ms-powerpoint" || ["ppt", "pptx", "odp", "key"].contains(ext) {
            return .powerpoint
        }
        if type.hasPrefix("image/") {
            return .image
        }
        if type.hasPrefix("text/") {
            return .text
        }
        if type.contains("zip") || type.contains("compressed") || ["zip", "rar", "7z", "gz", "tar"].contains(ext) {
            return .archive
        }
        return .other(fileExtension)
    }

    /// The tile's letters: the extension, else a short word of the kind.
    var tileText: String? {
        fileExtension ?? (kind == .pdf ? "PDF" : nil)
    }
}

extension TemplateFile {
    /// What its tile's line says: its kind and size ("PDF · 240 KB"), in the person's language.
    func line(locale: Locale) -> String {
        let kind = kindName(locale: locale)
        guard let size else { return kind }
        let written = Int64(size).formatted(ByteCountFormatStyle(style: .file, locale: locale))
        return String(format: localizedText("contact_file_line", locale: locale), locale: locale, kind, written)
    }

    func kindName(locale: Locale) -> String {
        switch kind {
        case .pdf: localizedText("contact_file_kind_pdf", locale: locale)
        case .word: localizedText("contact_file_kind_word", locale: locale)
        case .excel: localizedText("contact_file_kind_excel", locale: locale)
        case .powerpoint: localizedText("contact_file_kind_powerpoint", locale: locale)
        case .image: localizedText("contact_file_kind_image", locale: locale)
        case .text: localizedText("contact_file_kind_text", locale: locale)
        case .archive: localizedText("contact_file_kind_archive", locale: locale)
        case let .other(ext): ext ?? localizedText("contact_file_kind_file", locale: locale)
        }
    }
}
