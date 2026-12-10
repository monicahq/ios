// SPDX-FileCopyrightText: 2026 Monica Team and contributors <https://github.com/monicahq/ios/graphs/contributors>
//
// SPDX-License-Identifier: MPL-2.0

import SwiftUI

/// The Time zone group: the current zone, the search of a city or a country, and "Use my device".
/// Stateless. See `specs/018-account-preferences/contracts/ui.md`.
struct PreferencesTimezoneView: View {
    let state: PreferencesUiState
    let onQuery: (String) -> Void
    let onPickZone: (TimeZoneEntry) -> Void
    let onUseDevice: () -> Void
    let onHelp: () -> Void
    let onDismissFailure: () -> Void

    var body: some View {
        PreferencesCardView(
            title: "preferences_time_zone",
            isRunning: state.running == .timezone,
            help: ("preferences_time_zone_help_label", onHelp)
        ) {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 16) {
                    current(at: context.date)
                    search(at: context.date)
                }
            }
            Button(action: onUseDevice) {
                Label("preferences_use_device", systemImage: "location")
            }
            .buttonStyle(OutlinedButtonStyle())
            .disabled(!state.canUseDevice)
            .accessibilityHint(state.onlineBlock.map { Text($0.text) } ?? Text(verbatim: ""))
            if let block = state.onlineBlock, block != state.searchBlock {
                PreferencesBlockView(block: block)
            }
            PreferencesMessagesView(state: state, section: .timezone, onDismissFailure: onDismissFailure)
        }
        // The number found, once the typing pauses, said under the echo of the keys.
        .task(id: state.query) {
            guard !state.query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            var spoken = AttributedString(String(localized: "preferences_time_zone_results \(state.results.count)"))
            spoken.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(spoken).post()
        }
    }

    private func current(at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("preferences_time_zone_current")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
            Text(verbatim: state.preferences?.timezone ?? "")
                .font(.body.weight(.medium))
                .foregroundStyle(Color.ink)
            if let clock = state.currentClock(at: date) {
                Text(verbatim: clock)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.ink)
            }
            Text(state.timezoneSentence)
                .font(.subheadline)
                .foregroundStyle(Color.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func search(at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.groupedMuted)
                    .accessibilityHidden(true)
                TextField(
                    String(localized: "preferences_time_zone_search"),
                    text: Binding(get: { state.query }, set: { onQuery($0) })
                )
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityHint(Text(state.searchBlock?.text ?? String(localized: "preferences_time_zone_search_hint")))
                if !state.query.isEmpty {
                    Button { onQuery("") } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Color.groupedMuted)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(Text("preferences_time_zone_clear"))
                }
            }
            .monicaField(hasError: false)
            .disabled(!state.canSearch)
            if let block = state.searchBlock {
                PreferencesBlockView(block: block)
            }
            Text("preferences_time_zone_search_hint")
                .font(.footnote)
                .foregroundStyle(Color.groupedMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            if state.noResults {
                Text("preferences_time_zone_no_result")
                    .font(.subheadline)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(state.results) { zone in
                result(zone, at: date)
            }
        }
    }

    private func result(_ zone: TimeZoneEntry, at date: Date) -> some View {
        let isCurrent = zone.timezone == state.preferences?.timezone
        let format = state.preferences?.timeFormat ?? .twentyFour
        return Button { onPickZone(zone) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: zone.name)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                    Text(verbatim: [
                        zone.timezone,
                        PreferenceFormats.clock(of: zone.timezone, format: format, at: date),
                        PreferenceFormats.offset(of: zone.timezone, at: date),
                    ].compactMap(\.self).joined(separator: " · "))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Color.groupedMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.ink)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [
            zone.name, zone.timezone,
            PreferenceFormats.clock(of: zone.timezone, format: format, at: date),
            PreferenceFormats.offset(of: zone.timezone, at: date),
        ].compactMap(\.self).joined(separator: ", ")))
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
        .disabled(!state.canSearch)
    }
}
