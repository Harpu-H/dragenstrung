// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import AppKit
import Combine
import SwiftUI

/// Dragenstrung: the song pill. A small black capsule panel just under the
/// notch that
/// - drops in for four seconds when a new song starts (cover, title, artist
///   and a Lyrics toggle), then tucks back up, and
/// - while the Lyrics toggle is on, stays as long as music plays and shows
///   the synced line being sung.
/// It hides while nothing plays, while playback is paused, and while the
/// notch itself is open, peeking or showing a grown notice, so the two never
/// overlap. The panel never activates the app; it only takes the toggle's click.
///
/// Lyrics only load while NotchLyricsService is told someone shows them, so
/// while the toggle is on and a song is known the controller pins loading on
/// (NotchLyricsService.setPinned). Online lyrics stay the person's choice:
/// with them off nothing loads and the pill shows the song instead of a line.
final class DragonFloatingLyricsController {
    static let shared = DragonFloatingLyricsController()

    /// Dragenstrung: how long the new-song pill stays.
    private static let songDuration: TimeInterval = 4

    let model = DragonSongPillModel()
    private var panel: NSPanel?
    private var cancellables = Set<AnyCancellable>()
    /// Dragenstrung: the last song seen, so a change of song can be told
    /// apart from a pause or a gap between readings.
    private var lastIdentity: String?
    private var primed = false
    private var songUntil: Date?
    private var songEndWork: DispatchWorkItem?
    private var hideWork: DispatchWorkItem?
    private var pillSize = CGSize(width: 220, height: 40)

    private init() {
        // Dragenstrung: @Published and objectWillChange fire before the value
        // changes, so every refresh waits for the next turn of the main queue.
        let music = NotchMusicService.shared.$playback.map { _ in () }
        let lyrics = NotchLyricsService.shared.objectWillChange.map { _ in () }
        let notch = NotchService.shared
        let surface = Publishers.Merge5(notch.$expanded.map { _ in () }, notch.$peeking.map { _ in () },
                                        notch.$noticeExpanded.map { _ in () }, notch.$hiddenInFullscreen.map { _ in () },
                                        DragonNotificationPillController.shared.model.$active.map { _ in () })
        let center = NotificationCenter.default
        // Only the lyrics switch matters here, so other settings cost nothing.
        let settings = center.publisher(for: UserDefaults.didChangeNotification)
            .map { _ in Self.lyricsEnabled() }
            .removeDuplicates()
            .map { _ in () }
        let screens = center.publisher(for: NSApplication.didChangeScreenParametersNotification).map { _ in () }
        Publishers.Merge5(music, lyrics, surface, settings, screens)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.refresh() }
            .store(in: &cancellables)
    }

    private var lyricsOn: Bool { Self.lyricsEnabled() }

    private static func lyricsEnabled() -> Bool {
        UserDefaults.standard.bool(forKey: DefaultsKey.dragonLyricsPillEnabled) && NotchLyricsSupport.isEnabled()
    }

    /// Dragenstrung: called by NotchMusicService.apply() right after the lyrics
    /// service has seen the new reading, so a song's lyrics start loading at once.
    func playbackChanged(_ playback: NotchPlayback?) {
        NotchLyricsService.shared.setPinned(lyricsOn && playback != nil, playback: playback)
    }

    /// Dragenstrung: the view reports the pill's natural size; the panel
    /// follows it so no empty part of the panel blocks clicks.
    func pillSizeChanged(_ size: CGSize) {
        guard size.width > 1, size.height > 1, size != pillSize else { return }
        pillSize = size
        if let panel { place(panel) }
    }

    private static func identity(of playback: NotchPlayback) -> String? {
        if let item = playback.itemIdentifier, !item.isEmpty { return item }
        let track = playback.track
        let parts = [track.title, track.artist, track.album].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: "\u{1F}")
    }

    private func refresh() {
        let playback = NotchMusicService.shared.playback
        let lyricsOn = self.lyricsOn
        NotchLyricsService.shared.setPinned(lyricsOn && playback != nil, playback: playback)

        // Dragenstrung: a new song while playing starts the four second pop.
        // The first reading only sets where things are; gaps keep the last song.
        if let playback, let id = Self.identity(of: playback) {
            if primed, id != lastIdentity, playback.isPlaying { startSongPop() }
            lastIdentity = id
            // Primed by the first real song, not the empty reading at launch.
            primed = true
        }

        let notch = NotchService.shared
        // Dragenstrung: a notification pill takes the place while it shows.
        let blocked = notch.expanded || notch.peeking || notch.noticeExpanded || notch.hiddenInFullscreen
            || DragonNotificationPillController.shared.isActive
        let playing = playback?.isPlaying == true
        let songActive = songUntil.map { $0 > Date() } ?? false
        let mode: DragonSongPillModel.Mode?
        if !playing || blocked { mode = nil }
        else if songActive { mode = .song }
        else if lyricsOn { mode = .lyrics }
        else { mode = nil }
        apply(mode)
    }

#if DRAGON_SNAPSHOT
    /// Dragenstrung: the snapshot hook shows the new-song pop on demand.
    func dragonPopForSnapshot() {
        startSongPop()
        refresh()
    }
#endif

    private func startSongPop() {
        if model.shown {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : DragonPillRoom.show) {
                model.mode = .song
                model.pop += 1
            }
        }
        songUntil = Date().addingTimeInterval(Self.songDuration)
        songEndWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.songUntil = nil
            self?.refresh()
        }
        songEndWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.songDuration, execute: work)
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func apply(_ mode: DragonSongPillModel.Mode?) {
        if let mode {
            hideWork?.cancel()
            hideWork = nil
            let panel = self.panel ?? makePanel()
            place(panel)
            if !panel.isVisible { panel.orderFrontRegardless() }
            if model.mode != mode {
                // Dragenstrung: song and lyric content crossfade.
                withAnimation(.easeInOut(duration: 0.25)) { model.mode = mode }
            }
            if !model.shown {
                // Dragenstrung: the one spring of the pill, its drop in.
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : DragonPillRoom.show) {
                    model.shown = true
                }
            }
        } else if model.shown {
            // Dragenstrung: tucks back up with an ease-in, then leaves the screen.
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : DragonPillRoom.hide) { model.shown = false }
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.model.shown else { return }
                self.hideWork = nil
                self.panel?.orderOut(nil)
            }
            hideWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + DragonPillRoom.hideTime, execute: work)
        } else if panel?.isVisible == true, hideWork == nil {
            panel?.orderOut(nil)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        // Dragenstrung: the pill has nothing to click, so clicks pass through
        // to whatever sits under it.
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.animationBehavior = .none
        panel.sharingType = NotchSupport.showsInCaptures() ? .readOnly : .none
        let host = DragonPillHostingView(rootView: DragonFloatingLyricsView(model: model))
        // Dragenstrung: the panel keeps its own size; the pill reports its own.
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel
        return panel
    }

    private func place(_ panel: NSPanel) {
        // The island's own display, else a notched one, else the main one.
        let island = NotchService.shared.dragonDisplayID
        guard let screen = NSScreen.screens.first(where: { island != nil && $0.notchDisplayID == island })
                ?? NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
                ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        // Fixed and roomy: the pill changes width inside it without being cut.
        let width = min(max(pillSize.width, 460) + DragonPillRoom.side * 2, visible.width - 40).rounded(.up)
        let height = (pillSize.height + DragonPillRoom.gap + DragonPillRoom.bottom).rounded(.up)
        // Below the notch even when the menu bar hides itself.
        let menuBar = NSStatusBar.system.thickness
        let top = screen.frame.maxY - max(screen.safeAreaInsets.top, menuBar, screen.frame.maxY - visible.maxY)
        let frame = NSRect(x: (screen.frame.midX - width / 2).rounded(),
                           y: (top - height).rounded(),
                           width: width, height: height)
        if panel.frame != frame { panel.setFrame(frame, display: panel.isVisible) }
    }
}

/// Dragenstrung: what the pill shows, driven by the controller.
final class DragonSongPillModel: ObservableObject {
    enum Mode: Equatable { case song, lyrics }
    @Published var shown = false
    @Published var mode: Mode = .song
    /// Counts new songs that arrive while the pill is already up.
    @Published var pop = 0
}

/// Dragenstrung: takes the first click, so the toggle works without the
/// panel (or the app) becoming active first.
private final class DragonPillHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
