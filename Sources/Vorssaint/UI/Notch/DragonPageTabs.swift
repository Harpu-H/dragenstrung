// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the island's pages as words (Now, Controls, Tray), then a
/// grid button for every other page. The open one is white; the rest sit at
/// 45%. On the right side of the row sits the Lyrics pill toggle.
struct DragonPageTabs: View {
    @ObservedObject var service: NotchService
    @ObservedObject private var home = DragonHomeMode.shared
    @AppStorage(DefaultsKey.dragonLyricsPillEnabled) private var lyricsPill = false

    var body: some View {
        // Beside the camera the row is narrow, so it falls back step by step.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { tabs(tray: true, controls: true); more; lyricsToggle }.fixedSize()
            HStack(spacing: 10) { tabs(tray: true, controls: true); more }.fixedSize()
            HStack(spacing: 9) { tabs(tray: false, controls: true); more }.fixedSize()
            HStack(spacing: 8) { tabs(tray: false, controls: false); more }.fixedSize()
            more
        }
    }

    @ViewBuilder private func tabs(tray: Bool, controls: Bool) -> some View {
        tab("Now", on: service.selected == .controls && home.mode == .now) {
            home.mode = .now; service.select(.controls)
        }
        if controls {
            tab("Controls", on: service.selected == .controls && home.mode == .controls) {
                home.mode = .controls; service.select(.controls)
            }
        }
        if tray, service.modules.contains(.captures) {
            tab("Tray", on: service.selected == .captures) { service.select(.captures) }
        }
    }

    private var more: some View {
        NotchSectionsButton(action: service.toggleSections).opacity(0.5)
    }

    private func tab(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: on ? .semibold : .regular))
                .foregroundStyle(.white.opacity(on ? 1 : 0.45))
                .frame(height: 22)
                // Dragenstrung: an ember diamond scale under the open page.
                .overlay(alignment: .bottom) {
                    DragonDiamond().fill(DragonTone.ember)
                        .frame(width: 5, height: 5)
                        .opacity(on ? 1 : 0)
                        .offset(y: 3)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.smooth(duration: 0.2), value: on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Ember only while on, as every switch in the app.
    private var lyricsToggle: some View {
        Button {
            if !lyricsPill { UserDefaults.standard.set(true, forKey: DefaultsKey.notchLyricsEnabled) }
            lyricsPill.toggle()
        } label: {
            Text("Lyrics")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(lyricsPill ? Color(red: 1, green: 0.54, blue: 0) : .white.opacity(0.7))
                .padding(.horizontal, 8).padding(.vertical, 2)
                .overlay(Capsule().strokeBorder(lyricsPill ? Color(red: 1, green: 0.54, blue: 0) : .white.opacity(0.2),
                                                lineWidth: 0.5))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("Show lyrics in the pill under the notch")
        .accessibilityAddTraits(lyricsPill ? .isSelected : [])
    }
}
