// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: music content for the notch's hover peek (geometry.peek,
/// at least 340 wide and 62 tall under the camera). Cover 32pt, title over
/// artist, previous / play / next, and a thin progress line in the album
/// colour, with album glow and scales behind. NotchView shows it while the
/// island peeks and a song is known.
struct DragonMusicPeek: View {
    /// The notch's safe content top, so the row starts under the camera.
    var topInset: CGFloat
    @ObservedObject private var music = NotchMusicService.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let playback = music.playback
        let album = DragonTone.album(music.artworkTint)
        // The row and the line sit centred in the space under the camera, with
        // the same room above and below.
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                cover(playback?.track)
                VStack(alignment: .leading, spacing: 1) {
                    Text(playback?.track.title ?? FeatureStrings.radialMenu(l10n.language).mediaNowPlaying)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                    if let artist = playback?.track.artist, !artist.isEmpty {
                        Text(artist)
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 0) {
                    control("backward.fill", .previous, enabled: playback?.canSkipPrevious != false)
                    control(playback?.isPlaying == true ? "pause.fill" : "play.fill", .toggle, enabled: playback != nil)
                    control("forward.fill", .next, enabled: playback?.canSkipNext != false)
                }
            }
            progress(playback, tint: album)
        }
        .padding(.horizontal, NotchLayout.horizontalInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding(.top, topInset)
        .background { DragonBackdrop(tint: music.artworkTint, scaleWidth: 14) }
        .environment(\.colorScheme, .dark)
    }

    private func cover(_ track: RadialNowPlayingSnapshot?) -> some View {
        Group {
            if let artwork = music.artwork {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else if let icon = track.flatMap(RadialNowPlayingApplication.icon(for:)) {
                Image(nsImage: icon).resizable().interpolation(.high).scaledToFit().padding(3)
            } else {
                Color.white.opacity(0.08).overlay {
                    Image(systemName: "music.note").font(.system(size: 12)).foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .dragonCoverGlow(music.artworkTint, radius: 8)
        .accessibilityHidden(true)
    }

    private func control(_ symbol: String, _ command: NotchPlaybackCommand, enabled: Bool) -> some View {
        Button {
            _ = music.send(command)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(enabled ? 0.9 : 0.3))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    /// Dragenstrung: a 2pt line from the album colour to its accent, with a
    /// diamond scale at the playhead.
    @ViewBuilder
    private func progress(_ playback: NotchPlayback?, tint: Color) -> some View {
        if let playback, playback.hasPosition, playback.duration > 0 {
            Group {
                // Paused, the line stands still, so no clock ticks for it.
                if playback.isPlaying {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        progressLine(fraction: playback.position(at: context.date) / playback.duration, tint: tint)
                    }
                } else {
                    progressLine(fraction: playback.position(at: .now) / playback.duration, tint: tint)
                }
            }
            .accessibilityHidden(true)
        } else {
            Color.clear.frame(height: 7)
        }
    }

    private func progressLine(fraction raw: Double, tint: Color) -> some View {
        let fraction = min(1, max(0, raw.isFinite ? raw : 0))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12)).frame(height: 2)
                Capsule()
                    .fill(LinearGradient(colors: [tint, dragonAccent(music.artworkTint)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * fraction, height: 2)
                // Dragenstrung: a diamond scale marks the playhead.
                DragonDiamond()
                    .fill(.white)
                    .frame(width: 7, height: 7)
                    .offset(x: geo.size.width * fraction - 3.5)
            }
            .frame(height: 7)
        }
        .frame(height: 7)
    }
}
