// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the quick buttons as one black pill under the open island,
/// with faint scales. Hover lights a button ember; on states stay ember.
struct DragonQuickPill: View {
    @ObservedObject var service: NotchService
    let buttons: [NotchQuickButton]
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var awake = KeepAwakeManager.shared
    @ObservedObject private var microphone = MicMuteService.shared
    @ObservedObject private var recorder = ScreenRecorderService.shared
    @ObservedObject private var notifications = NotchNotificationService.shared
    @State private var hovered: UUID?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(buttons) { item($0) }
        }
        .padding(.horizontal, NotchQuickAccessLayout.pillPadding)
        .frame(height: NotchQuickAccessLayout.pillHeight)
        .background {
            ZStack {
                Capsule().fill(.black)
                DragonScales(color: .white, opacity: 0.14, scaleWidth: 10, fades: false)
                    .clipShape(Capsule())
            }
        }
        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.5).allowsHitTesting(false))
        .contentShape(Capsule())
        .environment(\.colorScheme, .dark)
    }

    private func item(_ button: NotchQuickButton) -> some View {
        let action = button.action ?? .explore
        let isBack = action == .explore && service.showingSections
        let on: Bool = {
            switch action {
            case .explore: return service.showingSections
            case .pin: return service.pinned
            case .control(.keepAwake): return awake.isActive
            case .control(.microphone): return microphone.isMuted
            case .control(.recording): return recorder.isRecording
            case .module(let module):
                return !service.showingSections && !service.showingAppPanel && service.selected == module
            default: return false
            }
        }()
        var title = action.title(l10n)
        var symbol = action.symbol
        switch action {
        case .explore where isBack: symbol = "arrow.uturn.backward"
        case .pin:
            title = service.pinned ? FeatureStrings.notch(l10n.language).unpin : FeatureStrings.notch(l10n.language).pin
            if service.pinned { symbol = "pin.fill" }
        case .control(.microphone):
            title = microphone.isMuted ? l10n.s.micUnmuteName : l10n.s.micMuteName
            symbol = microphone.controlSymbol
        default: break
        }
        // The volume page is named for what it does.
        if action == .module(.mixer) { title = NotchControlItem.volume.title(l10n) }
        if isBack { title = l10n.s.obBack } else if !button.label.isEmpty { title = button.label }
        let warning = action == .control(.microphone) ? microphone.warning?.message : nil
        let hover = hovered == button.id
        let lit = hover || on
        // A small ember dot while the list holds any notification.
        let badge = action == .module(.notifications) && !notifications.items.isEmpty && !on
        return Button {
            service.activateQuickAction(action)
        } label: {
            ZStack {
                Circle()
                    .fill(DragonTone.ember.opacity(hover ? 0.16 : 0))
                    .frame(width: 26, height: 26)
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(lit ? DragonTone.ember : .white.opacity(0.82))
                    .shadow(color: DragonTone.ember.opacity(hover ? 0.7 : 0), radius: 5)
            }
            .overlay(alignment: .topTrailing) {
                if badge {
                    Circle().fill(DragonTone.ember).frame(width: 5, height: 5).offset(x: -5, y: 7)
                }
            }
            .frame(width: NotchQuickAccessLayout.pillSlot, height: NotchQuickAccessLayout.pillHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hovered = button.id } else if hovered == button.id { hovered = nil }
        }
        .animation(.easeOut(duration: 0.15), value: hover)
        .help(warning ?? title)
        .accessibilityLabel(title)
        .accessibilityValue(warning ?? "")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("notch.quickAccess.\(button.id.uuidString)")
    }
}
