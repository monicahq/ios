// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

private enum Sample {
    static let personal = Vault(id: "personal", name: "Personal", description: nil, colour: .blue, isDefault: true, contactCount: 12)
    static let work = Vault(id: "work", name: "Work", description: nil, colour: .green, isDefault: false, contactCount: 1)
    static let long = Vault(
        id: "long",
        name: "The family, friends and neighbours I met over twenty years of travelling",
        description: nil, colour: .rust, isDefault: false, contactCount: 248
    )

    static func many() -> [Vault] {
        (1 ... 14).map {
            Vault(id: "v\($0)", name: "Vault \($0)", description: nil, colour: .violet, isDefault: false, contactCount: $0)
        }
    }
}

private struct Preview: View {
    let vaults: [Vault]
    let current: String

    var body: some View {
        VaultSwitcherSheetView(
            rows: VaultSwitcherRow.rows(vaults: vaults, current: current),
            onChoose: { _ in }, onAllVaults: {}, onClose: {}
        )
    }
}

#Preview("One vault") {
    Preview(vaults: [Sample.personal], current: "personal")
}

#Preview("Several vaults") {
    Preview(vaults: [Sample.personal, Sample.work, Sample.long], current: "work")
}

#Preview("Several vaults, dark, French") {
    Preview(vaults: [Sample.personal, Sample.work, Sample.long], current: "work")
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "fr"))
}

#Preview("Many vaults") {
    Preview(vaults: Sample.many(), current: "v3")
}

#Preview("Largest text, long name") {
    Preview(vaults: [Sample.personal, Sample.long], current: "long")
        .dynamicTypeSize(.accessibility5)
}
