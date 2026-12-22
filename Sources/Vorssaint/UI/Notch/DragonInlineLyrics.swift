// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the sung lyric line and the next one, under the song's title.
/// Shows nothing until synced lyrics are ready, so the player never jumps.
struct DragonInlineLyrics: View {
    let playback: NotchPlayback
    @ObservedObject private var service = NotchLyricsService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if service.state == .ready, let lyrics = service.lyrics, !lyrics.lines.isEmpty {
            TimelineView(.explicit(lyrics.changeDates(for: playback, offset: service.offset, from: .now))) { context in
                let active = lyrics.activeIndex(at: playback.position(at: context.date), offset: service.offset)
                let current = active.map { lyrics.lines[$0].text } ?? ""
                let nextIndex = (active ?? -1) + 1
                let next = nextIndex < lyrics.lines.count ? lyrics.lines[nextIndex].text : ""
                VStack(alignment: .leading, spacing: 1) {
                    Text(current.isEmpty ? "♪" : current)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                    Text(next.isEmpty ? " " : next)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.32))
                }
                .lineLimit(1)
                .id(active ?? -1)
                .transition(.opacity.combined(with: .offset(y: 4)))
                .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: active)
            }
            .accessibilityElement(children: .combine)
        }
    }
}
