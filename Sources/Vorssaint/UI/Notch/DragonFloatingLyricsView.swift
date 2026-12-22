// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the song pill under the notch: black capsule with faint scales.
/// Song mode: round cover, title over artist, slit eye. Lyrics mode: the
/// synced line being sung, crossfading line to line; when
/// no line can be shown it falls back to the song.
struct DragonFloatingLyricsView: View {
    @ObservedObject var model: DragonSongPillModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if model.shown {
                DragonSongPill(mode: model.mode)
                    // A new song while the pill is up grows a fresh one.
                    .id(model.pop)
                    .fixedSize()
                    .background {
                        GeometryReader { geo in
                            Color.clear.preference(key: DragonPillSizeKey.self, value: geo.size)
                        }
                    }
                    // Dragenstrung: grows out of the notch and shrinks back in, like
                    // the notification pill; with Reduce Motion it only fades.
                    .transition(reduceMotion ? .opacity : .dragonFromNotch)
            }
        }
        .padding(.top, DragonPillRoom.gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onPreferenceChange(DragonPillSizeKey.self) { size in
            DragonFloatingLyricsController.shared.pillSizeChanged(size)
        }
    }
}

private struct DragonPillSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// Dragenstrung: the capsule itself.
private struct DragonSongPill: View {
    let mode: DragonSongPillModel.Mode
    @ObservedObject private var music = NotchMusicService.shared
    @ObservedObject private var lyricsService = NotchLyricsService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.dragonLyricsPillEnabled) private var lyricsOn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    var body: some View {
        HStack(spacing: 10) {
            // Dragenstrung: no button in the pill; the menu and the island's
            // tab row switch lyrics on and off.
            ZStack {
                if mode == .lyrics, let lyricView { lyricView.transition(.opacity) }
                else { songRow.transition(.opacity) }
            }
        }
        .padding(.leading, mode == .song || lyricView == nil ? 7 : 14)
        .padding(.trailing, 14)
        .padding(.vertical, 7)
        .background {
            // Dragenstrung: black capsule with faint scales in the album colour.
            ZStack {
                Capsule().fill(.black)
                DragonScales(color: DragonTone.album(music.artworkTint), opacity: 0.16, scaleWidth: 10, fades: false)
                    .clipShape(Capsule())
            }
        }
        .overlay(Capsule().strokeBorder(DragonTone.album(music.artworkTint).opacity(0.25), lineWidth: 0.5))
        .environment(\.colorScheme, .dark)
    }

    // MARK: Song

    private var songRow: some View {
        let track = music.playback?.track
        return HStack(spacing: 8) {
            DragonPillCover(artwork: music.artwork, source: track)
                .scaleEffect(settled ? 1 : 0.5)
                .opacity(settled ? 1 : 0)
            VStack(alignment: .leading, spacing: 1) {
                Text(track?.title ?? FeatureStrings.radialMenu(l10n.language).mediaNowPlaying)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                if let artist = track?.artist, !artist.isEmpty {
                    Text(artist)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 240, alignment: .leading)
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : 4)
            // Dragenstrung: the slit eye watches the new song in.
            DragonSlitEye(width: 13, color: DragonTone.album(music.artworkTint).opacity(0.9))
                .padding(.leading, 2)
                .opacity(settled ? 1 : 0)
        }
        .accessibilityElement(children: .combine)
        // Cover and title land a beat after the capsule; again for each song.
        .task(id: track?.title ?? "") {
            if reduceMotion { settled = true; return }
            settled = false
            try? await Task.sleep(nanoseconds: 170_000_000)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.6)) { settled = true }
        }
    }

    // MARK: Lyrics

    /// Dragenstrung: the live line, or nil when lyrics are not ready (the
    /// pill then shows the song so the toggle stays in reach).
    private var lyricView: AnyView? {
        guard lyricsService.state == .ready, let lyrics = lyricsService.lyrics, !lyrics.lines.isEmpty,
              let playback = music.playback, playback.isPlaying else { return nil }
        let offset = lyricsService.offset
        return AnyView(
            TimelineView(.explicit(lyrics.changeDates(for: playback, offset: offset, from: .now))) { context in
                let active = lyrics.activeIndex(at: playback.position(at: context.date), offset: offset)
                let line = active.map { lyrics.lines[$0].text.trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
                ZStack {
                    if line.isEmpty {
                        // Dragenstrung: a pause in the song keeps the pill, quietly.
                        Image(systemName: "music.note")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4))
                            .id(-1)
                            .transition(.opacity)
                    } else {
                        Text(line)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: 420)
                            .id(active ?? -1)
                            .transition(.opacity)
                            .accessibilityLabel(line)
                    }
                }
                .frame(minHeight: 26)
                // Dragenstrung: lines crossfade; with Reduce Motion they just swap.
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: active)
            }
        )
    }

    // MARK: Toggle
}

/// Dragenstrung: the round 26pt cover, or the player's icon, or a note.
private struct DragonPillCover: View {
    let artwork: NSImage?
    let source: RadialNowPlayingSnapshot?

    var body: some View {
        Group {
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else if let icon = source.flatMap(RadialNowPlayingApplication.icon(for:)) {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFit().padding(3)
            } else {
                Color.white.opacity(0.08).overlay {
                    Image(systemName: "music.note").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .frame(width: 26, height: 26)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .dragonCoverGlow(NotchMusicService.shared.artworkTint, radius: 7)
        .accessibilityHidden(true)
    }
}
