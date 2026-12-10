// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// A file or an image: what the field holds, or the file picked to replace it, then Replace and
/// Remove. A file comes from Files, an image from the photo library. Stateless but for the pickers'
/// own selection.
struct FileEditorView: View {
    let field: TemplateField
    let file: FileDraft
    let path: FieldPath
    var focus: AccessibilityFocusState<FieldPath?>.Binding
    let hint: Text
    let onPick: (PickedFile) -> Void
    let onPickFailed: () -> Void
    let onRemove: () -> Void

    @State private var isImporting = false
    @State private var photo: PhotosPickerItem?
    @Environment(\.locale) private var locale

    private var isImage: Bool {
        field.type == "image"
    }

    private var uploadsAvailable: Bool {
        field.offer?.uploadsAvailable ?? true
    }

    var body: some View {
        current
            .accessibilityFocused(focus, equals: path)
            .accessibilityHint(hint)
        if uploadsAvailable {
            if isImage {
                PhotosPicker(selection: $photo, matching: .images) {
                    Text(file.isEmpty ? "section_edit_choose_photo" : "section_edit_replace")
                }
                .onChange(of: photo) { _, item in
                    guard let item else { return }
                    Task { await load(item) }
                }
            } else {
                Button(file.isEmpty ? "section_edit_choose_file" : "section_edit_replace") { isImporting = true }
                    .fileImporter(isPresented: $isImporting, allowedContentTypes: fileContentTypes(field.offer?.acceptedMimeTypes ?? [])) {
                        read($0)
                    }
            }
        } else {
            Text("section_edit_uploads_off")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        if !file.isEmpty {
            Button("section_edit_remove", role: .destructive, action: onRemove)
        }
    }

    /// The file the field will hold once saved, and what happens to it.
    @ViewBuilder
    private var current: some View {
        if let picked = file.picked {
            fileLine(name: picked.name, detail: fileSizeText(picked.data.count, locale: locale), note: "section_edit_file_picked")
        } else if let kept = file.kept {
            fileLine(
                name: kept.name,
                detail: kept.size.map { fileSizeText($0, locale: locale) },
                note: file.removed ? "section_edit_file_removed" : nil
            )
        } else {
            Text("section_edit_no_file")
                .foregroundStyle(Color.groupedMuted)
        }
    }

    private func fileLine(name: String, detail: String?, note: LocalizedStringResource?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: isImage ? "photo" : "doc")
                .foregroundStyle(Color.ink)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name)
                    .foregroundStyle(Color.ink)
                    .strikethrough(file.removed)
                if let detail {
                    Text(verbatim: detail)
                        .font(.subheadline)
                        .foregroundStyle(Color.groupedMuted)
                }
                if let note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Color.groupedMuted)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    // MARK: Picking

    private func read(_ result: Result<URL, Error>) {
        guard case let .success(url) = result else {
            onPickFailed()
            return
        }
        let granted = url.startAccessingSecurityScopedResource()
        defer {
            if granted {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard let data = try? Data(contentsOf: url) else {
            onPickFailed()
            return
        }
        let type = UTType(filenameExtension: url.pathExtension)
        onPick(PickedFile(name: url.lastPathComponent, mimeType: type?.preferredMIMEType ?? "application/octet-stream", data: data))
    }

    private func load(_ item: PhotosPickerItem) async {
        defer { photo = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            onPickFailed()
            return
        }
        let type = item.supportedContentTypes.first { $0.conforms(to: .image) } ?? .jpeg
        let name = "photo.\(type.preferredFilenameExtension ?? "jpg")"
        onPick(PickedFile(name: name, mimeType: type.preferredMIMEType ?? "image/jpeg", data: data))
    }
}
