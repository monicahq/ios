// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

// The two controls that float over the list of vaults, drawn in Liquid Glass as in the design.
// Each has three looks (specs/003-vaults-list/research.md, R8):
// - iOS 26 and later: the system's glass;
// - earlier versions: the standard material, or a solid fill for the dark button;
// - Reduce Transparency on: solid, whatever the version, so nothing behind can blur the text.

extension View {
    /// The round account button's background.
    func floatingCircle() -> some View {
        modifier(FloatingCircle())
    }

    /// The "New vault" capsule: the screen's main action, floating at the bottom.
    func floatingPrimaryButton() -> some View {
        modifier(FloatingPrimaryButton())
    }
}

private struct FloatingCircle: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color.groupedCard, in: Circle())
                .overlay(Circle().strokeBorder(Color.hairlineStrong, lineWidth: 1))
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: .circle)
        } else {
            content.background(.regularMaterial, in: Circle())
        }
    }
}

private struct FloatingPrimaryButton: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let solid = reduceTransparency
        if !solid, #available(iOS 26.0, *) {
            content.buttonStyle(.glassProminent).tint(Color.primaryFill)
        } else {
            content.buttonStyle(FloatingCapsuleButtonStyle(hasShadow: !solid))
        }
    }
}

/// "New vault" before glass, or with Reduce Transparency: a solid capsule in the primary colour.
private struct FloatingCapsuleButtonStyle: ButtonStyle {
    let hasShadow: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.onPrimaryFill)
            .background(Color.primaryFill, in: Capsule())
            .shadow(color: .black.opacity(hasShadow ? 0.2 : 0), radius: 15, y: 10)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

extension View {
    /// A capsule floating over the content (the vault menu, the tab bar), with the looks of
    /// `floatingCircle()`.
    func floatingCapsule() -> some View {
        modifier(FloatingCapsule())
    }
}

private struct FloatingCapsule: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color.groupedCard, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.hairlineStrong, lineWidth: 1))
        } else if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: .capsule)
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}
