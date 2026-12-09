// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The states of "Edit contact", as `specs/014-contact-edit/contracts/ui.md` draws them.

@MainActor
private enum Preview {
    static var chandler: ContactSummary {
        var summary = ContactSummary(
            id: "chandlerbing", name: "Chandler Bing", hasPhoto: false, isFavourite: true, isPartial: false, isArchived: false,
            isMe: false, age: 32, templateName: "Personal", lastInTouch: nil, updatedAt: nil
        )
        summary.firstName = "Chandler"
        summary.middleName = "Muriel"
        summary.lastName = "Bing"
        summary.nickname = "Chan"
        return summary
    }

    static func state(_ change: (inout ContactEditUiState) -> Void = { _ in }) -> ContactEditUiState {
        var state = ContactEditUiState(summary: chandler, staleSince: nil)
        change(&state)
        return state
    }

    static func screen(_ state: ContactEditUiState) -> ContactEditScreen {
        ContactEditScreen(
            state: state,
            onChange: { _, _ in }, onChangeNameOrder: { _ in }, onSaveName: {},
            onAskDelete: {}, onConfirmDelete: {}, onCancelDelete: {},
            onTryAgain: {}, onDismissFailure: {},
            onCancel: {}, onConfirmDiscard: {}, onKeepEditing: {}
        )
    }
}

#Preview("Edit contact") {
    Preview.screen(Preview.state())
}

#Preview("Name refused, dark") {
    Preview.screen(Preview.state {
        $0.name[.prefix] = String(repeating: "Dr ", count: 20)
        $0.fieldErrors = [.prefix: "The prefix field must not be greater than 50 characters."]
    })
    .preferredColorScheme(.dark)
}

#Preview("Offline, largest text") {
    Preview.screen(Preview.state {
        $0.staleSince = .now.addingTimeInterval(-3 * 3600)
        $0.name[.lastName] = "Bong"
        $0.failed = .init(action: .saveName, failure: .offline)
    })
    .dynamicTypeSize(.accessibility5)
}

#Preview("Saving") {
    Preview.screen(Preview.state {
        $0.name[.lastName] = "Bong"
        $0.running = .saveName
    })
}

#Preview("Nickname refused") {
    Preview.screen(Preview.state {
        $0.name[.nickname] = String(repeating: "Chan", count: 70)
        $0.fieldErrors = [.nickname: "The nickname field must not be greater than 255 characters."]
    })
}

#Preview("Deleting") {
    Preview.screen(Preview.state { $0.running = .delete })
}

#Preview("Delete refused, dark") {
    Preview.screen(Preview.state {
        $0.failed = .init(action: .delete, failure: .refused("You are not allowed to delete this contact."))
    })
    .preferredColorScheme(.dark)
}

#Preview("The contact that represents you, dark") {
    Preview.screen(ContactEditUiState(
        summary: ContactSummary(
            id: "me", name: "Regis Freyd", hasPhoto: false, isFavourite: false, isPartial: false, isArchived: false, isMe: true,
            age: nil, templateName: nil, lastInTouch: nil, updatedAt: nil
        ),
        staleSince: nil
    ))
    .preferredColorScheme(.dark)
}
