// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: which face the island's home shows: the Now view (player
/// beside a short list) or the original controls (mixer, mic, shortcuts).
final class DragonHomeMode: ObservableObject {
    static let shared = DragonHomeMode()
    enum Mode { case now, controls }
    @Published var mode: Mode = .now
}

/// Dragenstrung: the home page. Picks the Now view or the controls.
struct DragonHome: View {
    @ObservedObject var service: NotchService
    let size: CGSize
    @ObservedObject private var mode = DragonHomeMode.shared

    var body: some View {
        if mode.mode == .now {
            DragonNowView(size: size)
        } else {
            NotchControlsView(service: service, size: size)
        }
    }
}

/// Dragenstrung: the open island's Now view. The player on the left, the
/// visualizer on the right. Album colour for
/// the music parts, with the album glow and faint dragon scales behind.
struct DragonNowView: View {
    let size: CGSize
    @ObservedObject private var music = NotchMusicService.shared
    @ObservedObject private var l10n = L10n.shared

    private var album: Color { music.artworkTint?.color ?? .white.opacity(0.85) }

    var body: some View {
        // Centred in the page height, so the space under the tabs and above the
        // island's edge stays even instead of pooling at the bottom.
        HStack(alignment: .center, spacing: 18) {
            player
                .frame(maxWidth: .infinity, alignment: .leading)
            if music.playback != nil {
                visualizer
                    .frame(width: max(150, size.width * 0.36))
            }
        }
        .padding(.horizontal, 4)
        .frame(width: size.width, height: size.height, alignment: .center)
        .background { DragonBackdrop(tint: music.artworkTint).padding(-NotchLayout.horizontalInset).padding(.top, -48) }
        .onAppear { music.refreshAutomation() }
    }

    @ViewBuilder private var player: some View {
        if let playback = music.playback {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Button { NotchService.shared.select(.music) } label: {
                        NotchArtwork(image: music.artwork, size: 80, source: playback.track)
                            .dragonCoverGlow(music.artworkTint)
                    }
                    .buttonStyle(NotchButtonStyle(cornerRadius: 12))
                    .help(FeatureStrings.radialMenu(l10n.language).mediaNowPlaying)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(playback.track.title ?? "")
                            .font(.system(size: 16, weight: .semibold)).lineLimit(1)
                        Text(playback.track.artist ?? playback.track.album ?? "")
                            .font(.system(size: 12)).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
                    }
                }
                NotchMusicTimeline(playback: playback, service: music, tint: album,
                                   timesBeside: true, glow: dragonAccent(music.artworkTint))
                NotchMusicTransport(playback: playback, compact: true)
                    .frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("Nothing playing").font(.system(size: 13, weight: .semibold))
                Button("Open music") { _ = NotchPreferredPlayer.open() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
    }

    /// Seven bars, one per audio band, in the album's accent. They rest flat
    /// while paused and follow the player's real output while it plays.
    private var visualizer: some View {
        NotchLiveEqualizerBars(isPlaying: music.playback?.isPlaying ?? false, bars: 7, barWidth: 9,
                               height: 96, tint: dragonAccent(music.artworkTint))
            .shadow(color: dragonAccent(music.artworkTint).opacity(0.45), radius: 8)
    }
}

/// Dragenstrung: the hover peek while nothing plays: what is next on the
/// calendar, else a quiet "Nothing playing". Clicking the island opens it as
/// usual.
struct DragonIdlePeek: View {
    var topInset: CGFloat
    @ObservedObject private var calendar = NotchCalendarService.shared

    var body: some View {
        TimelineView(.everyMinute) { context in
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    if let event = nextEvent(after: context.date) {
                        Text(event.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        Text(event.start.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 10)).foregroundStyle(.white.opacity(0.55))
                    } else {
                        Text("Nothing playing").font(.system(size: 12, weight: .semibold))
                        Text("Click to open").font(.system(size: 10)).foregroundStyle(.white.opacity(0.55))
                    }
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.top, topInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func nextEvent(after now: Date) -> NotchCalendarEvent? {
        calendar.events.filter { !$0.allDay && $0.end > now && $0.start.timeIntervalSince(now) < 12 * 3600 }
            .min { $0.start < $1.start }
    }
}
